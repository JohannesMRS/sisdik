const { z } = require('zod');

const loginSchema = z.object({
  identifier: z.string().trim().min(1),
  password: z.string().min(1),
});

const changePasswordSchema = z.object({
  currentPassword: z.string().min(1),
  newPassword: z.string().min(1),
  confirmPassword: z.string().min(1),
}).refine((value) => value.newPassword === value.confirmPassword, {
  message: 'Konfirmasi password tidak sama.',
  path: ['confirmPassword'],
});

const forgotPasswordSchema = z.object({
  identifier: z.string().trim().min(1),
});

const biometricEnableSchema = z.object({
  deviceId: z.string().trim().min(1).max(100),
});

const biometricDisableSchema = z.object({
  deviceId: z.string().trim().min(1).max(100),
});

const biometricLoginSchema = z.object({
  identifier: z.string().trim().min(1),
  deviceId: z.string().trim().min(1).max(100),
  token: z.string().trim().min(32).max(128),
});

const faceVerifySchema = z.object({
  identifier: z.string().trim().min(1).max(30),
  challengeId: z.string().uuid(),
});

module.exports = {
  loginSchema,
  changePasswordSchema,
  forgotPasswordSchema,
  biometricEnableSchema,
  biometricDisableSchema,
  biometricLoginSchema,
  faceVerifySchema,
};
