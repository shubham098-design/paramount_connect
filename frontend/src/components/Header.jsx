import { useLocation } from "react-router-dom";
import { LogIn, LogOut, Menu } from "lucide-react";

export default function Header({ isOpen, setIsOpen, onLogout, preview = false }) {
  const location = useLocation();
  const pageTitle = {
    "/dashboard": "Dashboard",
    "/referrals": "Referral Gate",
    "/coordinators": "Coordinators",
    "/clients": "Clients & Proposals",
    "/shares": "Share Approvals",
    "/email-alerts": "Email Alerts",
    "/settings": "Server & Settings",
  }[location.pathname] ?? "Dashboard";

  return (
    <header className="admin-topbar">
      <button
          type="button"
          onClick={() => setIsOpen(!isOpen)}
          className="admin-menu-toggle"
          aria-label="Open navigation"
          aria-expanded={isOpen}
        >
          <Menu size={18} />
      </button>
      <span className="admin-topbar-title">{pageTitle}</span>
      <button
          type="button"
          onClick={onLogout}
          aria-label={preview ? "Admin login" : "Log out"}
          className="admin-topbar-logout"
        >
          {preview ? <LogIn size={16} /> : <LogOut size={16} />}
          <span>{preview ? "Admin login" : "Logout"}</span>
      </button>
    </header>
  );
}
