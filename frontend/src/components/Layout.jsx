import { useEffect, useState } from "react";
import { useNavigate } from "react-router-dom";
import Header from "./Header";
import Sidebar from "./Sidebar";
import { signOutAdmin } from "../services/api";
import { dispatchAdminDataRefresh } from "../services/adminDataRefresh";
import useAdminChangeEvents from "../hooks/useAdminChangeEvents";
import "./admin-ui.css";

export default function Layout({ children, preview = false }) {
  const navigate = useNavigate();
  const [isOpen, setIsOpen] = useState(() => window.innerWidth < 900 ? false : true);
  useAdminChangeEvents(!preview);

  useEffect(() => {
    const desktopQuery = window.matchMedia("(min-width: 901px)");
    const handleViewportChange = (event) => setIsOpen(event.matches);
    desktopQuery.addEventListener("change", handleViewportChange);
    return () => desktopQuery.removeEventListener("change", handleViewportChange);
  }, []);

  useEffect(() => {
    const refreshWhenVisible = () => {
      if (document.visibilityState === "visible") dispatchAdminDataRefresh();
    };
    document.addEventListener("visibilitychange", refreshWhenVisible);
    return () => {
      document.removeEventListener("visibilitychange", refreshWhenVisible);
    };
  }, []);

  const handleLogout = async () => {
    const error = await signOutAdmin();
    navigate("/login", { replace: true });
    if (error) window.alert(`Signed out locally. ${error}`);
  };

  return (
    <div className="admin-shell">
      <Sidebar
        isOpen={isOpen}
        setIsOpen={setIsOpen}
        onLogout={handleLogout}
        preview={preview}
      />

      <div className={`admin-main ${isOpen ? "admin-main--sidebar-open" : ""}`}>
        <Header
          isOpen={isOpen}
          setIsOpen={setIsOpen}
          onLogout={handleLogout}
          preview={preview}
        />

        <div className="admin-content">
          {children}
        </div>
      </div>
    </div>
  );
}
