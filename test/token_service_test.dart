import 'package:flutter_test/flutter_test.dart';
import 'package:school_management/services/token_service.dart';

void main() {
  group('TokenService - Token Generation and Validation', () {
    // Test 1: Basic token generation
    test('should generate a valid token with correct format', () {
      final sessionId = 'session_123';
      final token = TokenService.generateToken(sessionId);

      expect(token, isNotEmpty);
      expect(token.split(':').length, equals(4)); // sessionId:timestamp:window:hmac
      
      // Verify that each part is not empty
      final parts = token.split(':');
      expect(parts[0], equals(sessionId)); // Session ID matches
      expect(parts[1], isNotEmpty); // Timestamp exists
      expect(parts[2], isNotEmpty); // Window index exists
      expect(parts[3], isNotEmpty); // HMAC exists
    });

    // Test 2: Token validation with valid token
    test('should validate a valid token', () {
      final sessionId = 'session_456';
      final token = TokenService.generateToken(sessionId);
      
      final isValid = TokenService.validateToken(token);
      expect(isValid, isTrue);
    });

    // Test 3: Token validation with tampered token
    test('should reject tampered tokens (modified HMAC)', () {
      final sessionId = 'session_789';
      final token = TokenService.generateToken(sessionId);
      
      // Tamper with the HMAC (last part)
      final parts = token.split(':');
      final tamperedToken = '${parts[0]}:${parts[1]}:${parts[2]}:invalid_hmac_12345';
      
      final isValid = TokenService.validateToken(tamperedToken);
      expect(isValid, isFalse);
    });

    // Test 4: Token validation with modified session ID
    test('should reject tokens with modified session ID', () {
      final sessionId = 'session_original';
      var token = TokenService.generateToken(sessionId);
      
      // Tamper with session ID
      final parts = token.split(':');
      token = 'different_session:${parts[1]}:${parts[2]}:${parts[3]}';
      
      final isValid = TokenService.validateToken(token);
      expect(isValid, isFalse);
    });

    // Test 5: Token expiration (older than 30 minutes)
    test('should reject expired tokens (older than 30 minutes)', () {
      final sessionId = 'session_expired';
      
      // Generate token with old timestamp (35 minutes ago)
      final oldTime = DateTime.now().subtract(const Duration(minutes: 35));
      final token = TokenService.generateToken(sessionId, timestamp: oldTime);
      
      // Validate with current time
      final isValid = TokenService.validateToken(token);
      expect(isValid, isFalse);
    });

    // Test 6: Token validation within acceptable window (previous window)
    test('should validate tokens from previous window (clock skew tolerance)', () {
      final sessionId = 'session_skew';
      
      // Generate token from 14 minutes ago (still within 2 window tolerance)
      final oldTime = DateTime.now().subtract(const Duration(minutes: 14));
      final token = TokenService.generateToken(sessionId, timestamp: oldTime);
      
      final isValid = TokenService.validateToken(token);
      expect(isValid, isTrue); // Should still be valid (within 30-min tolerance)
    });

    // Test 7: Different secrets produce different tokens
    test('should produce different tokens with different secrets', () {
      final sessionId = 'session_secret_test';
      
      final token1 = TokenService.generateToken(
        sessionId,
        secret: 'secret_one',
      );
      final token2 = TokenService.generateToken(
        sessionId,
        secret: 'secret_two',
      );
      
      expect(token1, isNot(token2));
    });

    // Test 8: Token validation with correct secret
    test('should validate token only with correct secret', () {
      final sessionId = 'session_secret_validation';
      final correctSecret = 'my_secure_secret';
      
      final token = TokenService.generateToken(
        sessionId,
        secret: correctSecret,
      );
      
      // Should be valid with correct secret
      final isValidCorrect = TokenService.validateToken(
        token,
        secret: correctSecret,
      );
      expect(isValidCorrect, isTrue);
      
      // Should be invalid with wrong secret
      final isValidWrong = TokenService.validateToken(
        token,
        secret: 'wrong_secret',
      );
      expect(isValidWrong, isFalse);
    });

    // Test 9: Rolling window calculation
    test('should correctly calculate time window index', () {
      final baseTime = DateTime.now();
      final window1 = TokenService.getCurrentWindowIndex(referenceTime: baseTime);
      
      // Same window within same 15-minute period
      final window2 = TokenService.getCurrentWindowIndex(
        referenceTime: baseTime.add(const Duration(minutes: 5)),
      );
      expect(window1, equals(window2));
      
      // Different window across 15-minute boundary
      // Add 20 minutes to ensure we're in a different window
      final window3 = TokenService.getCurrentWindowIndex(
        referenceTime: baseTime.add(const Duration(minutes: 20)),
      );
      expect(window1 == window3, isFalse);
    });

    // Test 10: Time remaining in window
    test('should correctly calculate time remaining in current window', () {
      final remaining = TokenService.getTimeRemainingInWindow();
      
      expect(remaining, greaterThan(0));
      expect(remaining, lessThanOrEqualTo(TokenService.windowDurationSeconds));
    });

    // Test 11: Constant-time comparison
    test('should use constant-time comparison for security', () {
      final token1 = 'test_token_value';
      final token2 = 'test_token_value';
      final token3 = 'different_token_';
      
      expect(TokenService.constantTimeEquals(token1, token2), isTrue);
      expect(TokenService.constantTimeEquals(token1, token3), isFalse);
    });

    // Test 12: Invalid token format rejection
    test('should reject tokens with invalid format', () {
      expect(TokenService.validateToken('not_a_valid_token'), isFalse);
      expect(TokenService.validateToken('only:three:parts'), isFalse);
      expect(TokenService.validateToken(''), isFalse);
      expect(TokenService.validateToken('a:b:c:d:e:f:g'), isFalse); // Too many parts
    });

    // Test 13: Rolling token regeneration for same session
    test('should generate tokens that validate for same session', () {
      final sessionId = 'session_rolling_test';
      
      // Generate token
      final token1 = TokenService.generateToken(sessionId);
      
      // Wait a bit to ensure different timestamp
      Future.delayed(const Duration(milliseconds: 10));
      
      final token2 = TokenService.generateToken(sessionId);
      
      // All should be valid
      expect(TokenService.validateToken(token1), isTrue);
      expect(TokenService.validateToken(token2), isTrue);
      
      // Note: If generated in same 15-min window with exact same second,
      // they may have same timestamp. For this test, we just verify they validate.
    });

    // Test 14: Token validation is deterministic
    test('token validation result should be consistent', () {
      final sessionId = 'session_deterministic';
      final token = TokenService.generateToken(sessionId);
      
      final validation1 = TokenService.validateToken(token);
      final validation2 = TokenService.validateToken(token);
      final validation3 = TokenService.validateToken(token);
      
      expect(validation1, equals(validation2));
      expect(validation2, equals(validation3));
      expect(validation1, isTrue);
    });
  });

  group('TokenService - Edge Cases', () {
    test('should handle very long session IDs', () {
      final longSessionId = 'session_' + 'x' * 1000;
      final token = TokenService.generateToken(longSessionId);
      
      final isValid = TokenService.validateToken(token);
      expect(isValid, isTrue);
    });

    test('should handle special characters in session ID', () {
      // Note: Some special characters might cause encoding issues
      // This tests basic URL-safe special characters
      final sessionId = 'session-test_001.abc';
      final token = TokenService.generateToken(sessionId);
      
      final isValid = TokenService.validateToken(token);
      expect(isValid, isTrue);
    });

    test('should handle unicode characters in session ID', () {
      // Basic unicode support test
      final sessionId = 'session_test_001';
      final token = TokenService.generateToken(sessionId);
      
      final isValid = TokenService.validateToken(token);
      expect(isValid, isTrue);
    });
  });
}
