import jwt
import os
from datetime import datetime, timedelta
from functools import wraps
from flask import request, jsonify
from werkzeug.security import generate_password_hash, check_password_hash
from models import User, ConversationKey, Conversation, db
import secrets
import base64
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
from cryptography.hazmat.backends import default_backend
from cryptography.hazmat.primitives import padding
import hashlib

# JWT secret key (in production, use environment variable)
JWT_SECRET = os.getenv('JWT_SECRET', 'your-secret-key-change-in-production')
JWT_ALGORITHM = 'HS256'
JWT_EXPIRATION_HOURS = 24

def generate_jwt_token(user_id):
    """Generate a JWT token for a user"""
    payload = {
        'user_id': user_id,
        'exp': datetime.utcnow() + timedelta(hours=JWT_EXPIRATION_HOURS),
        'iat': datetime.utcnow()
    }
    return jwt.encode(payload, JWT_SECRET, algorithm=JWT_ALGORITHM)

def verify_jwt_token(token):
    """Verify and decode a JWT token"""
    try:
        payload = jwt.decode(token, JWT_SECRET, algorithms=[JWT_ALGORITHM])
        return payload
    except jwt.ExpiredSignatureError:
        return None
    except jwt.InvalidTokenError:
        return None

def hash_password(password):
    """Hash a password using werkzeug"""
    return generate_password_hash(password)

def verify_password(password_hash, password):
    """Verify a password against its hash"""
    return check_password_hash(password_hash, password)

def derive_key_from_password(password, salt):
    """Derive a 32-byte key from password and salt using PBKDF2"""
    return hashlib.pbkdf2_hmac('sha256', password.encode(), salt.encode(), 100000, 32)

def encrypt_key_for_user(conversation_key, user_password, salt):
    """Encrypt a conversation key using a password-derived key"""
    key = derive_key_from_password(user_password, salt)
    iv = secrets.token_bytes(16)
    
    cipher = Cipher(algorithms.AES(key), modes.CBC(iv), backend=default_backend())
    encryptor = cipher.encryptor()
    
    # Pad the key to 32 bytes
    padder = padding.PKCS7(128).padder()
    padded_data = padder.update(conversation_key.encode()) + padder.finalize()
    
    encrypted = encryptor.update(padded_data) + encryptor.finalize()
    
    # Return base64-encoded IV + encrypted data
    return base64.b64encode(iv + encrypted).decode('utf-8')

def decrypt_key_for_user(encrypted_key_b64, user_password, salt):
    """Decrypt a conversation key using a password-derived key"""
    encrypted_data = base64.b64decode(encrypted_key_b64)
    iv = encrypted_data[:16]
    encrypted = encrypted_data[16:]
    
    key = derive_key_from_password(user_password, salt)
    
    cipher = Cipher(algorithms.AES(key), modes.CBC(iv), backend=default_backend())
    decryptor = cipher.decryptor()
    
    padded_data = decryptor.update(encrypted) + decryptor.finalize()
    
    # Unpad
    unpadder = padding.PKCS7(128).unpadder()
    decrypted = unpadder.update(padded_data) + unpadder.finalize()
    
    return decrypted.decode('utf-8')

def require_auth(f):
    """Decorator to require authentication for an endpoint"""
    @wraps(f)
    def decorated_function(*args, **kwargs):
        token = None
        
        # Check for token in Authorization header
        auth_header = request.headers.get('Authorization')
        if auth_header:
            try:
                token = auth_header.split(' ')[1]  # Bearer <token>
            except IndexError:
                return jsonify({'error': 'Invalid authorization header format'}), 401
        
        if not token:
            return jsonify({'error': 'Authentication required'}), 401
        
        # Verify token
        payload = verify_jwt_token(token)
        if not payload:
            return jsonify({'error': 'Invalid or expired token'}), 401
        
        # Add user_id to request context
        request.current_user_id = payload['user_id']
        
        return f(*args, **kwargs)
    
    return decorated_function

def get_current_user_id():
    """Get the current authenticated user ID from request context"""
    return getattr(request, 'current_user_id', None)

def create_conversation_key(conversation_id, participant_ids, user_passwords):
    """
    Create encryption keys for a conversation.
    Generates a random key and encrypts it for each participant using their password.
    
    Args:
        conversation_id: The conversation ID
        participant_ids: List of user IDs participating in the conversation
        user_passwords: Dict mapping user_id to password (for key encryption)
    
    Returns:
        The plain conversation key (to be used for encryption)
    """
    # Generate a random 32-byte key for the conversation
    conversation_key = secrets.token_urlsafe(32)
    
    # For each participant, encrypt the key using their password
    for user_id in participant_ids:
        user = User.query.get(user_id)
        if not user:
            continue
        
        password = user_passwords.get(user_id)
        if not password:
            # If password not provided, we can't encrypt for this user
            # In production, you might want to handle this differently
            continue
        
        # Generate a salt for this user's key derivation
        salt = secrets.token_urlsafe(16)
        
        # Encrypt the conversation key for this user
        encrypted_key = encrypt_key_for_user(conversation_key, password, salt)
        
        # Store in database
        conv_key = ConversationKey(
            conversationId=conversation_id,
            userId=user_id,
            encryptedKey=encrypted_key,
            keyDerivationSalt=salt
        )
        db.session.add(conv_key)
    
    db.session.commit()
    return conversation_key

def get_conversation_key_for_user(conversation_id, user_id, user_password):
    """
    Retrieve and decrypt the conversation key for a specific user.
    
    Args:
        conversation_id: The conversation ID
        user_id: The user ID
        user_password: The user's password (for decryption)
    
    Returns:
        The decrypted conversation key, or None if not found/invalid
    """
    conv_key = ConversationKey.query.filter_by(
        conversationId=conversation_id,
        userId=user_id
    ).first()
    
    if not conv_key:
        return None
    
    try:
        decrypted_key = decrypt_key_for_user(
            conv_key.encryptedKey,
            user_password,
            conv_key.keyDerivationSalt
        )
        return decrypted_key
    except Exception as e:
        print(f"Error decrypting conversation key: {e}")
        return None

