import { useEffect, useRef, useState } from "react";
import { Link, useLocation } from "react-router-dom";
import {
  BellRing,
  BriefcaseBusiness,
  FileCheck2,
  LayoutDashboard,
  LogIn,
  LogOut,
  Settings,
  UserRound,
  X,
} from "lucide-react";
import { adminRequest } from "../services/api";
import useAdminRefreshVersion from "../hooks/useAdminRefreshVersion";

const BADGE_REQUESTS = [
  ["referrals", "admin/referrals/requests?limit=1"],
  ["shares", "admin/shares?status=pending&limit=1"],
];

export default function Sidebar({
  isOpen,
  setIsOpen,
  onLogout,
  preview = false,
}) {
  const location = useLocation();
  const [badgeData, setBadgeData] = useState({ path: "", entries: {} });
  const [notifications, setNotifications] = useState([]);
  const baselineCounts = useRef(null);
  const notificationId = useRef(0);
  const refreshVersion = useAdminRefreshVersion(["referrals", "shares"]);

  useEffect(() => {
    let isMounted = true;
    let latestRequest = 0;
    const refreshCounts = async () => {
      const requestId = ++latestRequest;
      const entries = await Promise.all(BADGE_REQUESTS.map(async ([key, path]) => {
        try {
          const response = await adminRequest(path);
          if (!Number.isFinite(response.total)) {
            throw new Error("The backend returned an invalid navigation count.");
          }
          return [key, { count: response.total, error: "" }];
        } catch (error) {
          return [key, {
            count: null,
            error: error instanceof Error ? error.message : "Could not load navigation count.",
          }];
        }
      }));
      if (isMounted && requestId === latestRequest) {
        if (baselineCounts.current === null) {
          baselineCounts.current = Object.fromEntries(
            entries.map(([key, entry]) => [key, Number.isFinite(entry.count) ? entry.count : 0]),
          );
        } else {
          const newNotifications = [];
          for (const [key, entry] of entries) {
            if (!entry.error && Number.isFinite(entry.count)) {
              const increase = entry.count - (baselineCounts.current[key] || 0);
              if (increase > 0) {
                newNotifications.push({
                  id: ++notificationId.current,
                  title: key === "referrals"
                    ? `${increase} new referral request${increase === 1 ? "" : "s"}`
                    : `${increase} new document/share request${increase === 1 ? "" : "s"}`,
                  path: key === "referrals" ? "/referrals" : "/shares",
                });
              }
              baselineCounts.current[key] = entry.count;
            }
          }
          if (newNotifications.length) {
            setNotifications((current) => [...newNotifications, ...current].slice(0, 3));
          }
        }
        setBadgeData((current) => {
          const previousEntries = current.path === location.pathname
            ? current.entries
            : {};
          const refreshedEntries = Object.fromEntries(entries.map(([key, entry]) => {
            const previousEntry = previousEntries[key];
            return entry.error && Number.isFinite(previousEntry?.count)
              ? [key, { ...entry, count: previousEntry.count }]
              : [key, entry];
          }));
          return { path: location.pathname, entries: refreshedEntries };
        });
      }
    };

    void refreshCounts();
    return () => {
      isMounted = false;
    };
  }, [location.pathname, refreshVersion]);

  const currentCounts = badgeData.path === location.pathname ? badgeData.entries : {};
  const hasCountError = Object.values(currentCounts).some((entry) => entry.error);

  const menu = [
    { name: "Dashboard", path: "/dashboard", icon: LayoutDashboard },
    { name: "Referral Gate", path: "/referrals", icon: FileCheck2, badgeKey: "referrals" },
    { name: "Coordinators", path: "/coordinators", icon: UserRound },
    { name: "Clients & Proposals", path: "/clients", icon: BriefcaseBusiness },
    { name: "Share Approvals", path: "/shares", icon: FileCheck2, badgeKey: "shares" },
    { name: "Email Alerts", path: "/email-alerts", icon: BellRing },
    { name: "Server & Settings", path: "/settings", icon: Settings },
  ];

  return (
    <>
      {isOpen && (
        <button
          type="button"
          className="admin-sidebar-overlay"
          onClick={() => setIsOpen(false)}
          aria-label="Close navigation"
        />
      )}

      <aside
        className={`admin-sidebar ${isOpen ? "admin-sidebar--open" : ""}`}
        aria-label="Main navigation"
      >
        <div className="admin-sidebar-brand">
          <div className="admin-sidebar-brand-copy">
            <img
              className="admin-brand-logo"
              src="/paramount-connect-icon.png"
              alt=""
            />
            <div>
              <span className="admin-brand-name">Paramount Connect</span>
              <span className="admin-brand-caption">Admin panel</span>
            </div>
          </div>
          <button
            type="button"
            className="admin-sidebar-close"
            onClick={() => setIsOpen(false)}
            aria-label="Close navigation"
          >
            <X size={18} aria-hidden="true" />
          </button>
        </div>

        <div className="admin-sidebar-content">
          <nav className="admin-nav">
            {menu.map((item) => {
              const isActive = location.pathname === item.path;
              const badge = item.badgeKey ? currentCounts[item.badgeKey] : null;
              return (
                <Link
                  key={item.name}
                  to={item.path}
                  onClick={() => {
                    if (window.innerWidth < 900) setIsOpen(false);
                  }}
                  className={`admin-nav-link ${isActive ? "is-active" : ""}`}
                  aria-current={isActive ? "page" : undefined}
                >
                  <item.icon size={15} strokeWidth={1.8} aria-hidden="true" />
                  <span>{item.name}</span>
                  {badge?.error && (
                    <span
                      className="admin-nav-link-badge admin-nav-link-badge--error"
                      title={badge.error}
                      aria-label={`${item.name} count unavailable`}
                    >
                      !
                    </span>
                  )}
                  {badge && badge.count > 0 && (
                    <span className="admin-nav-link-badge">{badge.count}</span>
                  )}
                </Link>
              );
            })}
          </nav>
          {hasCountError && (
            <p className="admin-nav-count-error" role="status">
              Some navigation counts could not be loaded.
            </p>
          )}
        </div>

        <div className="admin-sidebar-footer">
          <div className="admin-user-avatar" aria-hidden="true">A</div>
          <div className="admin-user-copy">
            <span>Paramount Connect</span>
            <small>Admin portal</small>
          </div>
          <button
            type="button"
            className="admin-sidebar-logout"
            onClick={() => {
              if (window.innerWidth < 900) setIsOpen(false);
              onLogout();
            }}
            aria-label={preview ? "Admin login" : "Log out"}
            title={preview ? "Admin login" : "Log out"}
          >
            {preview ? <LogIn size={17} /> : <LogOut size={17} />}
          </button>
        </div>
      </aside>
      {notifications.length > 0 && (
        <div className="admin-notifications" role="region" aria-label="New request notifications">
          {notifications.map((notification) => (
            <div className="admin-notification" key={notification.id}>
              <Link
                className="admin-notification-content"
                to={notification.path}
                onClick={() => setNotifications((current) =>
                  current.filter((item) => item.id !== notification.id))}
              >
                <BellRing size={16} aria-hidden="true" />
                <span>{notification.title}</span>
              </Link>
              <button
                type="button"
                aria-label="Dismiss notification"
                onClick={(event) => {
                  event.stopPropagation();
                  setNotifications((current) =>
                    current.filter((item) => item.id !== notification.id));
                }}
              >
                <X size={14} aria-hidden="true" />
              </button>
            </div>
          ))}
        </div>
      )}
    </>
  );
}
