import { Navigate } from "react-router-dom";
import { hasAdminSession, requiresPasswordChange } from "../services/api";

export default function ProtectedRoute({ children }) {
  if (!hasAdminSession()) {
    return <Navigate to="/" replace />;
  }
  if (requiresPasswordChange()) {
    return <Navigate to="/" replace />;
  }
  return children;
}