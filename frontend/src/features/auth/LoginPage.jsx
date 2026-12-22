import { useState } from "react";
import { useNavigate } from "react-router-dom";
import {
  adminRequest,
  clearAdminSession,
  requiresPasswordChange,
  signInAdmin,
  verifyAdminOtp,
} from "../../services/api";
import "./login.css";

const REMEMBERED_IDENTIFIER_KEY = "adminRememberedIdentifier";

function getRememberedIdentifier() {
  try {
    return localStorage.getItem(REMEMBERED_IDENTIFIER_KEY) ?? "";
  } catch {
    return "";
  }
}

export default function LoginPage() {
  const [identifier, setIdentifier] = useState(getRememberedIdentifier);
  const [password, setPassword] = useState("");
  const [otpToken, setOtpToken] = useState("");
  const [otp, setOtp] = useState("");
  const [rememberIdentifier, setRememberIdentifier] = useState(
    () => getRememberedIdentifier() !== "",
  );
  const [passwords, setPasswords] = useState({
    currentPassword: "",
    newPassword: "",
    confirmPassword: "",
  });
  const [mustChangePassword, setMustChangePassword] = useState(
    requiresPasswordChange,
  );
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [errorMessage, setErrorMessage] = useState("");
  const [noticeMessage, setNoticeMessage] = useState("");
  const navigate = useNavigate();

  const rememberLoginIdentifier = () => {
    try {
      if (rememberIdentifier) {
        localStorage.setItem(REMEMBERED_IDENTIFIER_KEY, identifier.trim());
      } else {
        localStorage.removeItem(REMEMBERED_IDENTIFIER_KEY);
      }
    } catch {
      setNoticeMessage("Browser storage is unavailable; your email won't be remembered.");
    }
  };

  const handleSubmit = async (event) => {
    event.preventDefault();
    if (isSubmitting) return;
    setErrorMessage("");
    setNoticeMessage("");
    setIsSubmitting(true);

    try {
      if (mustChangePassword) {
        if (passwords.newPassword !== passwords.confirmPassword) {
          setErrorMessage("The new passwords do not match.");
          return;
        }
        await adminRequest("auth/change-password", {
          method: "POST",
          body: {
            currentPassword: passwords.currentPassword,
            newPassword: passwords.newPassword,
          },
        });
        clearAdminSession();
        setMustChangePassword(false);
        setPasswords({
          currentPassword: "",
          newPassword: "",
          confirmPassword: "",
        });
        setPassword("");
        setNoticeMessage("Password changed. Sign in again with your new password.");
        return;
      }

      let result;
      if (otpToken) {
        result = await verifyAdminOtp(otpToken, otp);
        setOtpToken("");
        setOtp("");
      } else {
        result = await signInAdmin(identifier.trim(), password);
        if (result.otpRequired === true) {
          if (typeof result.otpToken !== "string" || !result.otpToken) {
            throw new Error("The server did not return an admin verification token.");
          }
          setOtpToken(result.otpToken);
          setNoticeMessage("A sign-in code was emailed to your admin email address.");
          return;
        }
      }
      rememberLoginIdentifier();
      if (result.mustChangePassword === true || requiresPasswordChange()) {
        setMustChangePassword(true);
        return;
      }

      navigate("/dashboard", { replace: true });
    } catch (error) {
      setErrorMessage(
        error instanceof Error ? error.message : "Could not sign in.",
      );
    } finally {
      setIsSubmitting(false);
    }
  };

  const heading = mustChangePassword
    ? "Change your password"
    : otpToken
      ? "Verify your email"
      : "Welcome back, Admin";

  return (
    <main className="login-page">
      <section className="login-promo">
        <div className="login-promo-brand">
          <img src="/paramount-connect-icon.png" alt="" />
          <div className="login-promo-brand-copy">
            <span>Paramount Connect</span>
            <small>Admin panel</small>
          </div>
        </div>
        <div className="login-promo-copy">
          <h1>Verify, approve and grow your coordinator network</h1>
          <p>
            Issue referral codes, check Aadhaar and documents, and control what
            company details are shared.
          </p>
        </div>
      </section>
      <section className="login-form-panel">
        <form onSubmit={handleSubmit} className="login-card">
          <div className="login-eyebrow">ADMIN WEB PORTAL</div>
          <h2>{heading}</h2>
          {mustChangePassword ? (
            <>
              <p className="login-helper login-stage-copy">
                Choose a new password before opening your admin dashboard.
              </p>
              <label className="login-field">
                <span>Current password</span>
                <input
                  type="password"
                  autoComplete="current-password"
                  value={passwords.currentPassword}
                  onChange={(event) =>
                    setPasswords((current) => ({
                      ...current,
                      currentPassword: event.target.value,
                    }))
                  }
                  required
                />
              </label>
              <label className="login-field">
                <span>New password</span>
                <input
                  type="password"
                  autoComplete="new-password"
                  minLength={8}
                  maxLength={128}
                  value={passwords.newPassword}
                  onChange={(event) =>
                    setPasswords((current) => ({
                      ...current,
                      newPassword: event.target.value,
                    }))
                  }
                  required
                />
              </label>
              <label className="login-field">
                <span>Confirm new password</span>
                <input
                  type="password"
                  autoComplete="new-password"
                  minLength={8}
                  maxLength={128}
                  value={passwords.confirmPassword}
                  onChange={(event) =>
                    setPasswords((current) => ({
                      ...current,
                      confirmPassword: event.target.value,
                    }))
                  }
                  required
                />
              </label>
            </>
          ) : otpToken ? (
            <>
              <p className="login-helper login-stage-copy">
                Enter the 6-digit code sent to your admin email address.
              </p>
              <label className="login-field">
                <span>Verification code</span>
                <input
                  type="text"
                  inputMode="numeric"
                  autoComplete="one-time-code"
                  pattern="[0-9]{6}"
                  maxLength={6}
                  value={otp}
                  onChange={(event) => setOtp(event.target.value.replace(/\D/g, ""))}
                  required
                />
              </label>
              <button
                className="login-secondary"
                type="button"
                onClick={() => {
                  setOtpToken("");
                  setOtp("");
                  setPassword("");
                  setErrorMessage("");
                  setNoticeMessage("");
                }}
              >
                Use a different account
              </button>
            </>
          ) : (
            <>
              <label className="login-field">
                <span>Admin email or mobile</span>
                <input
                  type="text"
                  autoComplete="username"
                  placeholder="admin@company.in"
                  value={identifier}
                  onChange={(event) => setIdentifier(event.target.value)}
                  required
                />
              </label>
              <label className="login-field">
                <span>Password</span>
                <input
                  type="password"
                  autoComplete="current-password"
                  placeholder="Enter password"
                  value={password}
                  onChange={(event) => setPassword(event.target.value)}
                  required
                />
              </label>
              <label className="login-remember">
                <input
                  type="checkbox"
                  checked={rememberIdentifier}
                  onChange={(event) => setRememberIdentifier(event.target.checked)}
                />
                <span>Remember email on this device</span>
              </label>
            </>
          )}
          {noticeMessage && (
            <p className="login-notice" role="status">{noticeMessage}</p>
          )}
          {errorMessage && (
            <p className="login-error" role="alert">{errorMessage}</p>
          )}
          <button type="submit" className="login-submit" disabled={isSubmitting}>
            {isSubmitting
              ? "Please wait..."
              : mustChangePassword
                ? "Change password"
                : otpToken
                  ? "Verify code"
                  : "Sign In"}
          </button>
          <p className="login-helper">
            Coordinators and clients use the mobile app.
          </p>
        </form>
      </section>
    </main>
  );
}
