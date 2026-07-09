import 'package:crypto/crypto.dart';
import 'dart:convert';

/// Service for generating and validating cryptographically secure rolling QR tokens
class TokenService {
  // Secret key for HMAC - In production, this should be stored securely and fetched from secure storage
  // For local development, use a placeholder that should always be overridden by the caller.
  static const String _defaultSecret = 'REPLACE_WITH_SECURE_SECRET';
  
  // Time window for rolling tokens (in seconds) - 15 minutes
  static const int windowDurationSeconds = 900;

  /// Generates a cryptographic token for a QR code
  /// 
  /// The token format is: `sessionId:timestamp:window:hmac`
  /// Where:
  /// - sessionId: The unique session identifier
  /// - timestamp: Current timestamp (for debugging and validation)
  /// - window: Time window index (for rolling token validation)
  /// - hmac: HMAC-SHA256 of sessionId:timestamp:window using the secret key
  /// 
  /// This ensures tokens are verifiable and cannot be forged without the secret key.
  static String generateToken(
    String sessionId, {
    String? secret,
    DateTime? timestamp,
  }) {
    final secretKey = secret ?? _defaultSecret;
    final now = timestamp ?? DateTime.now();
    
    // Calculate the current time window (15-min intervals)
    final windowIndex = (now.millisecondsSinceEpoch ~/ (windowDurationSeconds * 1000)).toString();
    
    // Create the data to sign
    final dataToSign = '$sessionId:${now.millisecondsSinceEpoch}:$windowIndex';
    
    // Generate HMAC-SHA256
    final hmac = Hmac(sha256, utf8.encode(secretKey));
    final digest = hmac.convert(utf8.encode(dataToSign));
    
    // Return combined token
    return '$sessionId:${now.millisecondsSinceEpoch}:$windowIndex:${digest.toString()}';
  }

  /// Validates a rolling token
  /// 
  /// Returns true if:
  /// - Token has correct format
  /// - HMAC signature is valid
  /// - Token is not expired (within current and previous window)
  /// 
  /// Allows for clock skew by accepting tokens from previous window window
  static bool validateToken(
    String token, {
    String? secret,
    DateTime? validationTime,
  }) {
    try {
      final secretKey = secret ?? _defaultSecret;
      final now = validationTime ?? DateTime.now();
      
      // Parse token
      final parts = token.split(':');
      if (parts.length != 4) return false;
      
      final sessionId = parts[0];
      final timestamp = int.tryParse(parts[1]);
      final windowIndex = parts[2];
      final providedHmac = parts[3];
      
      if (timestamp == null || providedHmac.isEmpty) return false;
      
      // Check if token is too old (more than 2 windows old = 30 minutes)
      final tokenAge = now.millisecondsSinceEpoch - timestamp;
      if (tokenAge > (windowDurationSeconds * 2 * 1000)) {
        return false;
      }
      
      // Regenerate HMAC to verify
      final dataToSign = '$sessionId:$timestamp:$windowIndex';
      final hmac = Hmac(sha256, utf8.encode(secretKey));
      final expectedDigest = hmac.convert(utf8.encode(dataToSign)).toString();
      
      // Compare with provided HMAC (constant-time comparison for security)
      return constantTimeEquals(providedHmac, expectedDigest);
    } catch (e) {
      print('Token validation error: $e');
      return false;
    }
  }

  /// Constant-time string comparison to prevent timing attacks
  static bool constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    
    int result = 0;
    for (int i = 0; i < a.length; i++) {
      result |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return result == 0;
  }

  /// Get current time window index
  static int getCurrentWindowIndex({DateTime? referenceTime}) {
    final now = referenceTime ?? DateTime.now();
    return now.millisecondsSinceEpoch ~/ (windowDurationSeconds * 1000);
  }

  /// Get time remaining in current window (in seconds)
  static int getTimeRemainingInWindow({DateTime? referenceTime}) {
    final now = referenceTime ?? DateTime.now();
    final elapsedInWindow = (now.millisecondsSinceEpoch % (windowDurationSeconds * 1000)) ~/ 1000;
    return windowDurationSeconds - elapsedInWindow;
  }
}
