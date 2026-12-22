import { useEffect, useState } from "react";
import { useNavigate } from "react-router-dom";
import PageHeader from "../../components/PageHeader";
import { adminRequest } from "../../services/api";
import useAdminRefreshVersion from "../../hooks/useAdminRefreshVersion";
import "../admin/admin-pages.css";

const ACTION_ROUTES = {
  referral: "/referrals",
  share: "/shares",
  direct_deal: "/clients",
  call_slot: "/clients",
};

function createLoadingState() {
  return { data: null, status: "loading", error: "" };
}

function getErrorMessage(error) {
  return error instanceof Error ? error.message : "Could not load dashboard data.";
}

export default function DashboardPage() {
  const [query, setQuery] = useState("");
  const [summary, setSummary] = useState(createLoadingState);
  const [queue, setQueue] = useState(createLoadingState);
  const [funnel, setFunnel] = useState(createLoadingState);
  const navigate = useNavigate();
  const refreshVersion = useAdminRefreshVersion(["referrals", "shares"]);

  useEffect(() => {
    let isMounted = true;

    const loadSection = async (path, setState, selectData = (data) => data) => {
      try {
        const response = await adminRequest(path);
        const data = selectData(response);
        if (isMounted) setState({ data, status: "loaded", error: "" });
      } catch (error) {
        if (isMounted) {
          setState((current) => ({
            data: current.data,
            status: current.data === null ? "error" : "loaded",
            error: getErrorMessage(error),
          }));
        }
      }
    };

    void Promise.all([
      loadSection("admin/dashboard/summary", setSummary),
      loadSection("admin/dashboard/action-queue", setQueue, (response) => {
        if (!Array.isArray(response.items)) {
          throw new Error("The backend returned an invalid action queue.");
        }
        return response.items;
      }),
      loadSection("admin/dashboard/funnel", setFunnel),
    ]);

    return () => {
      isMounted = false;
    };
  }, [refreshVersion]);

  const metrics = [
    {
      label: "Total Coordinators",
      value: summary.data?.totalCoordinators,
      detail:
        summary.status === "loaded"
          ? `+${summary.data.verifiedThisWeek} verified this week`
          : summary.status === "error"
            ? "Could not load from server"
            : "Loading live data...",
    },
    {
      label: "Total Clients",
      value: summary.data?.totalClients,
      detail:
        summary.status === "loaded"
          ? `Avg ${summary.data.avgClientsPerCoordinator} per coordinator`
          : summary.status === "error"
            ? "Could not load from server"
            : "Loading live data...",
    },
    {
      label: "Awaiting Referral Code",
      value: summary.data?.awaitingReferral,
      detail:
        summary.status === "loaded"
          ? "Page-1 gate requests"
          : summary.status === "error"
            ? "Could not load from server"
            : "Loading live data...",
    },
  ];

  const liveActions = (queue.data ?? []).map((item, index) => ({
    id: `${item.type}-${item.entityId || index}`,
    title: item.title,
    subtitle: item.subtitle || "",
    action: item.actionLabel,
    route: ACTION_ROUTES[item.type],
    searchableText: `${item.type} ${item.entityId || ""}`,
  }));
  const actions = liveActions;
  const normalizedQuery = query.trim().toLowerCase();
  const filteredActions = actions.filter((item) =>
    `${item.title} ${item.subtitle} ${item.searchableText || ""}`
      .toLowerCase()
      .includes(normalizedQuery),
  );

  const referralProgress = funnel.data?.referralCodesIssued;
  const maxFunnelValue = Math.max(
    1,
    Number(referralProgress) || 0,
  );
  const staleRefreshErrors = [summary, queue, funnel]
    .filter((section) => section.data !== null && section.error)
    .map((section) => section.error);

  return (
    <main className="admin-screen">
      <PageHeader
        title="Network Overview"
        subtitle="Coordinators, documents, referral gate and approvals · Updates every 15 seconds"
        searchValue={query}
        onSearchChange={setQuery}
        searchPlaceholder="Search coordinators or clients"
      />
      {staleRefreshErrors.length > 0 && (
        <div className="screen-notice screen-notice--error" role="status">
          Live update failed; showing the last loaded data. {staleRefreshErrors.join(" ")}
        </div>
      )}
      <section className="metric-grid" aria-label="Network summary">
        {metrics.map((stat) => (
          <article className="metric-card" key={stat.label}>
            <p>{stat.label}</p>
            <strong>
              {summary.status === "error" ? "—" : (stat.value ?? "—")}
            </strong>
            <span>{stat.detail}</span>
          </article>
        ))}
      </section>
      {summary.status === "error" && (
        <p className="empty-state" role="alert">
          Could not load dashboard summary: {summary.error}
        </p>
      )}
      <section className="dashboard-panels">
        <article className="admin-card dashboard-action-card">
          <div className="card-heading">
            <h2>Action Queue</h2>
          </div>
          <div className="action-list">
            {queue.status === "loading" && (
              <div className="empty-state" role="status">
                Loading live actions...
              </div>
            )}
            {queue.status === "error" && (
              <div className="empty-state" role="alert">
                Could not load live actions: {queue.error}
              </div>
            )}
            {filteredActions.map((item, index) => (
              <div className="action-row" key={item.id}>
                <div className="action-row-copy">
                  <strong>{item.title}</strong>
                  {item.subtitle && <span>{item.subtitle}</span>}
                </div>
                {item.route && (
                  <button
                    type="button"
                    className={`button ${index < 2 ? "button-primary" : "button-outline"}`}
                    onClick={() => navigate(item.route)}
                  >
                    {item.action}
                  </button>
                )}
              </div>
            ))}
            {queue.status === "loaded" && !filteredActions.length && (
              <div className="empty-state">No actions match your search.</div>
            )}
          </div>
        </article>
        <article className="admin-card funnel-card">
          <div className="card-heading">
            <h2>Referral Progress</h2>
          </div>
          {funnel.status === "error" && (
            <div className="empty-state" role="alert">
              Could not load referral progress: {funnel.error}
            </div>
          )}
          {funnel.status === "loading" && (
            <div className="empty-state" role="status">
              Loading referral progress...
            </div>
          )}
          <div className="funnel-list">
            <div className="funnel-step">
              <div className="funnel-copy">
                <span>
                  <strong>Referral codes issued</strong>
                  <small>Sent via email</small>
                </span>
                <b>{funnel.status === "loaded" ? (referralProgress ?? 0) : "—"}</b>
              </div>
              <div className="funnel-track">
                <span
                  style={{
                    width: `${((Number(referralProgress) || 0) / maxFunnelValue) * 100}%`,
                  }}
                />
              </div>
            </div>
          </div>
        </article>
      </section>
    </main>
  );
}
