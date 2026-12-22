import { useEffect, useRef, useState } from "react";
import PageHeader from "../../components/PageHeader";
import Modal from "../../components/Modal";
import { adminRequest } from "../../services/api";
import useAdminRefreshVersion from "../../hooks/useAdminRefreshVersion";
import "./admin-pages.css";

const pageCopy = {
  referrals: ["Referral Code Gate", "Approve signups by emailing a unique referral code"],
  coordinators: ["Coordinators", "Coordinator profiles, contacts, location and documents"],
  clients: ["Clients & Proposals", "Live client proposals, direct-deal checks and follow-up calls"],
  shares: ["Share Approvals", "Review company information requests before releasing documents"],
  email: ["Email Alerts", "Email reminders for pending coordinator documents and client calls"],
  settings: ["Server & Settings", "Manage access rules and company documents"],
};
const CLIENT_PAGE_SIZE = 100;
const SHARE_PAGE_SIZE = 100;
const DEFAULT_ADMIN_SETTINGS = {
  allowedStates: ["Delhi", "Haryana", "Uttar Pradesh", "Punjab", "Rajasthan"],
  maxOperatingStates: 4,
  conferenceCallDays: 15,
};

function formatRelativeTime(value) {
  const timestamp = new Date(value).getTime();
  if (!Number.isFinite(timestamp)) return "—";

  const minutes = Math.max(0, Math.floor((Date.now() - timestamp) / 60000));
  if (minutes < 1) return "Just now";
  if (minutes < 60) return `${minutes} min ago`;

  const hours = Math.floor(minutes / 60);
  if (hours < 24) return `${hours} hr${hours === 1 ? "" : "s"} ago`;

  const days = Math.floor(hours / 24);
  return `${days} day${days === 1 ? "" : "s"} ago`;
}

function formatShortDate(value) {
  const date = new Date(value);
  return Number.isFinite(date.getTime()) ? date.toLocaleDateString() : "—";
}

function getRequestError(error) {
  return error instanceof Error ? error.message : "Could not complete the request.";
}

async function fetchEmailAlertData() {
  const [triggerResponse, logResponse] = await Promise.all([
    adminRequest("admin/email/triggers"),
    adminRequest("admin/email/logs?limit=100"),
  ]);
  return {
    triggers: Array.isArray(triggerResponse.items) ? triggerResponse.items : [],
    emailDeliveryConfigured: triggerResponse.emailDeliveryConfigured === true,
    logs: Array.isArray(logResponse.items) ? logResponse.items : [],
  };
}

function SearchablePage({ page, query, setQuery, children, onIssueReferral }) {
  const [title, subtitle] = pageCopy[page];
  return (
    <main className="admin-screen">
      <PageHeader
        title={title}
        subtitle={subtitle}
        searchValue={query}
        onSearchChange={setQuery}
        onIssueReferral={onIssueReferral}
      />
      {children}
    </main>
  );
}

function ReferralScreen() {
  const [query, setQuery] = useState("");
  const [requests, setRequests] = useState([]);
  const [modalOpen, setModalOpen] = useState(false);
  const [notice, setNotice] = useState("");
  const [errorMessage, setErrorMessage] = useState("");
  const [isLoading, setIsLoading] = useState(true);
  const [issuingId, setIssuingId] = useState("");
  const [isManualSending, setIsManualSending] = useState(false);
  const [emailDeliveryConfigured, setEmailDeliveryConfigured] = useState(null);
  const [form, setForm] = useState({ name: "", mobile: "", email: "", city: "", role: "coordinator" });
  const refreshVersion = useAdminRefreshVersion(["referrals"]);

  useEffect(() => {
    let isMounted = true;

    const loadRequests = async () => {
      try {
        const response = await adminRequest("admin/referrals/requests?limit=100");
        if (!Array.isArray(response.items)) {
          throw new Error("The backend returned an invalid referral request list.");
        }
        if (isMounted) {
          setRequests(response.items.map((item) => ({
            id: item._id,
            role: item.role || "coordinator",
            name: item.fullName,
            mobile: item.mobile,
            email: item.email,
            canIssue: Boolean(item.email),
            city: item.city,
            contacts: item.contactsSynced ?? null,
            requested: formatRelativeTime(item.createdAt),
          })));
          setEmailDeliveryConfigured(response.emailDeliveryConfigured === true);
          setErrorMessage("");
        }
      } catch (error) {
        if (isMounted) setErrorMessage(getRequestError(error));
      } finally {
        if (isMounted) setIsLoading(false);
      }
    };

    void loadRequests();
    return () => {
      isMounted = false;
    };
  }, [refreshVersion]);

  const filtered = requests.filter((item) =>
    `${item.name} ${item.mobile} ${item.email} ${item.city}`.toLowerCase().includes(query.toLowerCase()),
  );

  const issueCode = async (request) => {
    if (issuingId || !request.canIssue || !emailDeliveryConfigured) return;
    setIssuingId(request.id);
    setNotice("");
    setErrorMessage("");
    try {
      const result = request.role === "client"
        ? await adminRequest("admin/referrals", {
            method: "POST",
            body: {
              role: "client",
              name: request.name,
              mobile: request.mobile,
              email: request.email,
              city: request.city,
            },
          })
        : await adminRequest(
            `admin/referrals/${encodeURIComponent(request.id)}/issue`,
            { method: "POST" },
          );
      setRequests((current) => current.filter((item) => item.id !== request.id));
      setNotice(`Referral code emailed to ${result.recipientEmail || request.email}.`);
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setIssuingId("");
    }
  };

  const addManualRequest = async (event) => {
    event.preventDefault();
    if (isManualSending || !emailDeliveryConfigured) return;
    setIsManualSending(true);
    setNotice("");
    setErrorMessage("");
    try {
      const result = await adminRequest("admin/referrals", {
        method: "POST",
        body: {
          name: form.name,
          mobile: form.mobile || undefined,
          email: form.email,
          city: form.city || undefined,
          role: form.role,
        },
      });
      setModalOpen(false);
      setNotice(`Referral code emailed to ${result.recipientEmail || form.email}.`);
      setForm({ name: "", mobile: "", email: "", city: "", role: "coordinator" });
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setIsManualSending(false);
    }
  };

  return (
    <>
      <SearchablePage page="referrals" query={query} setQuery={setQuery} onIssueReferral={() => setModalOpen(true)}>
        {notice && <div className="screen-notice" role="status">{notice}</div>}
        {errorMessage && <div className="screen-notice screen-notice--error" role="alert">{errorMessage}</div>}
        <div className="info-banner">
          <div>
            <span>After the basic form, the app waits at the referral step until an admin emails a code.</span>
          </div>
          <span className={`status-badge ${emailDeliveryConfigured === true ? "status-badge--green" : "status-badge--blue"}`}>
            {emailDeliveryConfigured === null
              ? "Checking email setup..."
              : emailDeliveryConfigured
                ? "Email delivery ready"
                : "Email setup required"}
          </span>
        </div>
        <section className="admin-card data-card">
          <div className="card-heading">
            <h2>Pending requests</h2>
            <span className="count-badge">{requests.length} waiting</span>
          </div>
          {isLoading ? (
            <div className="empty-state" role="status">Loading referral requests...</div>
          ) : filtered.length ? (
            <div className="table-scroll">
              <table className="admin-table referral-table">
                <thead><tr><th>Applicant</th><th>Mobile & Email</th><th>City</th><th>VCF Sync</th><th>Requested</th><th /></tr></thead>
                <tbody>
                  {filtered.map((item) => (
                    <tr key={item.id}>
                      <td>
                        <strong>{item.name}</strong>
                        <small>{item.role === "client" ? "Client" : "Coordinator"}</small>
                      </td>
                      <td>{item.mobile}<small>{item.email}</small></td>
                      <td>{item.city}</td>
                      <td>{item.contacts == null ? "Not tracked" : <span className="status-badge status-badge--green">{item.contacts} contacts</span>}</td>
                      <td>{item.requested}</td>
                      <td><button className="button button-primary" type="button" disabled={Boolean(issuingId) || !item.canIssue || !emailDeliveryConfigured} onClick={() => issueCode(item)}>{issuingId === item.id ? "Sending email..." : item.canIssue && emailDeliveryConfigured ? "Generate & Send Code" : "Email unavailable"}</button></td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          ) : errorMessage && !requests.length ? (
            <div className="empty-state">Referral requests could not be loaded.</div>
          ) : <div className="empty-state">No referral requests match your search.</div>}
        </section>
      </SearchablePage>
      {modalOpen && (
        <Modal title="Issue a referral code" onClose={() => setModalOpen(false)}>
          <form onSubmit={addManualRequest}>
            <label className="form-field">
              <span>Applicant type</span>
              <select value={form.role} onChange={(event) => setForm({ ...form, role: event.target.value })}>
                <option value="coordinator">Coordinator</option>
                <option value="client">Client</option>
              </select>
            </label>
            <FormInput label="Applicant name" value={form.name} onChange={(value) => setForm({ ...form, name: value })} required />
            <FormInput label="Email address" type="email" value={form.email} onChange={(value) => setForm({ ...form, email: value })} required />
            <FormInput label="Mobile number" type="tel" value={form.mobile} onChange={(value) => setForm({ ...form, mobile: value })} />
            <FormInput label="City" value={form.city} onChange={(value) => setForm({ ...form, city: value })} />
            <p className="modal-help">The referral code will be sent to this email address.</p>
            <div className="modal-actions"><button className="button button-outline" type="button" onClick={() => setModalOpen(false)}>Cancel</button><button className="button button-primary" type="submit" disabled={isManualSending || !emailDeliveryConfigured}>{isManualSending ? "Sending email..." : "Issue & Email Code"}</button></div>
          </form>
        </Modal>
      )}
    </>
  );
}

function CoordinatorScreen() {
  const [query, setQuery] = useState("");
  const [items, setItems] = useState([]);
  const [selectedId, setSelectedId] = useState("");
  const [selectedDetail, setSelectedDetail] = useState(null);
  const [tab, setTab] = useState("ID Card");
  const [notice, setNotice] = useState("");
  const [errorMessage, setErrorMessage] = useState("");
  const [detailError, setDetailError] = useState("");
  const [isLoading, setIsLoading] = useState(true);
  const [isDetailLoading, setIsDetailLoading] = useState(false);
  const [isReminderSending, setIsReminderSending] = useState(false);
  const [accountAction, setAccountAction] = useState("");
  const [emailDeliveryConfigured, setEmailDeliveryConfigured] = useState(false);
  const selectedDetailId = useRef("");
  const refreshVersion = useAdminRefreshVersion(["coordinators"]);

  useEffect(() => {
    let isMounted = true;
    const loadCoordinators = async () => {
      try {
        const response = await adminRequest("admin/coordinators?limit=100");
        if (!Array.isArray(response.items)) {
          throw new Error("The backend returned an invalid coordinator list.");
        }
        if (isMounted) {
          setItems(response.items.map((item) => ({
            id: item._id,
            code: item.coordinatorCode || item._id,
            name: item.fullName,
            city: item.city,
            status: item.kycStatus === "verified"
              ? "Verified"
              : item.kycStatus === "pending_docs"
                ? "Pending docs"
                : item.status,
          })));
          setEmailDeliveryConfigured(response.emailDeliveryConfigured === true);
          setErrorMessage("");
          const currentSelectionExists = response.items.some(
            (item) => item._id === selectedDetailId.current,
          );
          if (!currentSelectionExists) {
            selectedDetailId.current = "";
            setSelectedDetail(null);
          }
          if (!response.items.length) setIsDetailLoading(false);
          setSelectedId((current) => (
            response.items.some((item) => item._id === current)
              ? current
              : response.items[0]?._id || ""
          ));
        }
      } catch (error) {
        if (isMounted) setErrorMessage(getRequestError(error));
      } finally {
        if (isMounted) setIsLoading(false);
      }
    };

    void loadCoordinators();
    return () => {
      isMounted = false;
    };
  }, [refreshVersion]);

  useEffect(() => {
    if (!selectedId) {
      return undefined;
    }
    let isMounted = true;
    const loadCoordinatorDetail = async () => {
      if (selectedDetailId.current !== selectedId) setIsDetailLoading(true);
      setDetailError("");
      try {
        const detail = await adminRequest(`admin/coordinators/${encodeURIComponent(selectedId)}`);
        if (!detail?.idCard) throw new Error("The backend returned an invalid coordinator profile.");
        if (isMounted) {
          setSelectedDetail(detail);
          selectedDetailId.current = selectedId;
        }
      } catch (error) {
        if (isMounted) setDetailError(getRequestError(error));
      } finally {
        if (isMounted) setIsDetailLoading(false);
      }
    };
    void loadCoordinatorDetail();
    return () => {
      isMounted = false;
    };
  }, [selectedId, refreshVersion]);

  useEffect(() => {
    if (!selectedId || tab !== "Location") return undefined;

    let isMounted = true;
    const refreshLocation = async () => {
      try {
        const detail = await adminRequest(`admin/coordinators/${encodeURIComponent(selectedId)}`);
        if (isMounted) setSelectedDetail(detail);
      } catch {
        // Keep the previously loaded location if a refresh fails.
      }
    };

    const refreshTimer = window.setInterval(() => void refreshLocation(), 15000);
    return () => {
      isMounted = false;
      window.clearInterval(refreshTimer);
    };
  }, [selectedId, tab]);

  const filtered = items.filter((item) =>
    `${item.code} ${item.name} ${item.city}`.toLowerCase().includes(query.toLowerCase()),
  );
  const selected = items.find((item) => item.id === selectedId);
  const tabs = ["ID Card", "Contacts", "Location", "Uploaded Documents", "Connected Clients"];

  const sendReminder = async () => {
    if (!selected || isReminderSending || !emailDeliveryConfigured) return;
    setIsReminderSending(true);
    setNotice("");
    setErrorMessage("");
    try {
      const result = await adminRequest(
        `admin/coordinators/${encodeURIComponent(selected.id)}/remind`,
        { method: "POST" },
      );
      setNotice(`Email reminder sent to ${result.recipientEmail || selectedDetail.idCard.email}.`);
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setIsReminderSending(false);
    }
  };

  const updateAccountStatus = async (status) => {
    if (!selected || accountAction) return;
    setAccountAction(status);
    setNotice("");
    setErrorMessage("");
    try {
      const result = await adminRequest(
        `admin/coordinators/${encodeURIComponent(selected.id)}/account-status`,
        { method: "PATCH", body: { status } },
      );
      setSelectedDetail((current) => current
        ? { ...current, accountStatus: result.status }
        : current);
      setNotice(`${selected.name}'s account is now ${result.status}.`);
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setAccountAction("");
    }
  };

  const deleteCoordinator = async () => {
    if (!selected || accountAction) return;
    const confirmed = window.confirm(
      `Permanently delete ${selected.name}'s coordinator account, documents and saved records? Connected clients will be kept and unassigned. This cannot be undone.`,
    );
    if (!confirmed) return;
    setAccountAction("delete");
    setNotice("");
    setErrorMessage("");
    try {
      const result = await adminRequest(
        `admin/coordinators/${encodeURIComponent(selected.id)}`,
        { method: "DELETE" },
      );
      setItems((current) => current.filter((item) => item.id !== selected.id));
      selectedDetailId.current = "";
      setSelectedDetail(null);
      setSelectedId("");
      setNotice(`${selected.name}'s account was permanently deleted.`);
      if (result.storageCleanupWarnings?.length) {
        setErrorMessage(result.storageCleanupWarnings.join(" "));
      }
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setAccountAction("");
    }
  };

  const documents = selectedDetail?.documents || [];
  const contacts = selectedDetail?.contacts || { items: [], total: 0 };
  const connectedClients = selectedDetail?.connectedClients || [];
  const currentLocation = selectedDetail?.location?.lastLocation;

  return (
    <SearchablePage page="coordinators" query={query} setQuery={setQuery}>
      {notice && <div className="screen-notice" role="status">{notice}</div>}
      {errorMessage && <div className="screen-notice screen-notice--error" role="alert">{errorMessage}</div>}
      {!emailDeliveryConfigured && !isLoading && <div className="screen-notice">Email reminders are unavailable until Gmail SMTP is configured on the server.</div>}
      <div className="coordinator-layout">
        <section className="admin-card coordinator-list">
          <label className="coordinator-filter"><input value={query} onChange={(event) => setQuery(event.target.value)} placeholder="Filter name, state, ID" /></label>
          {isLoading ? <div className="empty-state" role="status">Loading coordinators...</div> : filtered.map((item) => (
            <button type="button" className={`coordinator-list-item ${selected?.id === item.id ? "is-selected" : ""}`} key={item.id} onClick={() => { selectedDetailId.current = ""; setSelectedDetail(null); setSelectedId(item.id); setTab("ID Card"); setNotice(""); }}>
              <span><strong>{item.name}</strong><small>{item.code} · {item.city}</small></span>
              <StatusBadge value={item.status} />
            </button>
          ))}
          {!isLoading && !filtered.length && <div className="empty-state">No coordinators found.</div>}
        </section>
        <section className="admin-card coordinator-detail">
          {selected ? (
            <>
              <div className="coordinator-profile-head">
                <div className="coordinator-avatar">{selected.name.split(" ").map((part) => part[0]).slice(0, 2).join("")}</div>
                <div className="coordinator-profile-copy"><strong>{selected.name}</strong><span>{selected.code} · {selected.city}</span></div>
                <button className="button button-primary" type="button" disabled={!emailDeliveryConfigured || isReminderSending || !selectedDetail} onClick={sendReminder}>
                  {isReminderSending ? "Sending email..." : "Send Email Reminder"}
                </button>
              </div>
              {detailError && <div className="screen-notice screen-notice--error" role="alert">{detailError}</div>}
              {isDetailLoading ? <div className="empty-state" role="status">Loading coordinator profile...</div> : selectedDetail ? (
                <>
                  <div className="screen-tabs" role="tablist">
                    {tabs.map((item) => <button type="button" role="tab" aria-selected={tab === item} className={tab === item ? "is-active" : ""} key={item} onClick={() => setTab(item)}>{item}</button>)}
                  </div>
                  {tab === "ID Card" ? (
                    <div className="document-grid">
                      <article className="document-card">
                        <h3>Coordinator ID Card</h3>
                        <p>Name <strong>{selectedDetail.idCard.name}</strong></p>
                        <p>Coordinator ID <strong>{selectedDetail.idCard.coordinatorCode || selected.code}</strong></p>
                        <p>Mobile <strong>{selectedDetail.idCard.mobile || "Not provided"}</strong></p>
                        <p>Email <strong>{selectedDetail.idCard.email || "Not provided"}</strong></p>
                        <p>Blood group <strong>{selectedDetail.idCard.bloodGroup || "Not provided"}</strong></p>
                        <p>Home base <strong>{selectedDetail.idCard.homeBase || selected.city || "Not provided"}</strong></p>
                      </article>
                      <article className="document-card">
                        <h3>Account access</h3>
                        <p>
                          Login status
                          <StatusBadge value={selectedDetail.accountStatus === "active" ? "Active" : "Disabled"} />
                        </p>
                        <p>
                          Coordinator status
                          <StatusBadge value={selectedDetail.idCard.status} />
                        </p>
                        <div className="account-management-actions">
                          <button
                            className="button button-outline"
                            type="button"
                            disabled={Boolean(accountAction)}
                            onClick={() => void updateAccountStatus(
                              selectedDetail.accountStatus === "active" ? "disabled" : "active",
                            )}
                          >
                            {accountAction === "active"
                              ? "Activating..."
                              : accountAction === "disabled"
                                ? "Deactivating..."
                                : selectedDetail.accountStatus === "active"
                                  ? "Deactivate account"
                                  : "Activate account"}
                          </button>
                          <button
                            className="button button-danger"
                            type="button"
                            disabled={Boolean(accountAction)}
                            onClick={() => void deleteCoordinator()}
                          >
                            {accountAction === "delete" ? "Deleting..." : "Delete account"}
                          </button>
                        </div>
                      </article>
                    </div>
                  ) : tab === "Location" ? (
                    <div className="coordinator-tab-content">
                      <article className="document-card">
                        <h3>Coordinator location</h3>
                        <p>City <strong>{selectedDetail.location?.city || "Not provided"}</strong></p>
                        <p>Home base <strong>{selectedDetail.location?.homeBase || "Not provided"}</strong></p>
                        <p>Permanent address <strong>{selectedDetail.location?.permanentAddress || "Not provided"}</strong></p>
                        <p>Communication address <strong>{selectedDetail.location?.communicationAddress || "Not provided"}</strong></p>
                        {currentLocation && (
                          <>
                            <p className="current-location-row">
                              Current location <a href={`https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(
                                `${currentLocation.latitude},${currentLocation.longitude}`,
                              )}`} target="_blank" rel="noreferrer">
                                Open in Google Maps
                              </a>
                            </p>
                            <iframe
                              className="coordinator-location-map"
                              title="Coordinator current location on Google Maps"
                              src={`https://maps.google.com/maps?q=${encodeURIComponent(
                                `${currentLocation.latitude},${currentLocation.longitude}`,
                              )}&z=15&output=embed`}
                              loading="lazy"
                              referrerPolicy="no-referrer-when-downgrade"
                            />
                          </>
                        )}
                        <span className={`status-badge ${selectedDetail.location?.liveLocationSharingEnabled ? "status-badge--green" : ""}`}>
                          Live location {selectedDetail.location?.liveLocationSharingEnabled ? "on" : "off"}
                        </span>
                      </article>
                    </div>
                  ) : tab === "Contacts" ? (
                    <div className="coordinator-tab-content">
                      <article className="document-card">
                        <h3>Saved contacts <span className="count-badge">{contacts.total}</span></h3>
                        {contacts.items.length ? <div className="coordinator-contact-list">
                          {contacts.items.map((contact) => (
                            <div className="coordinator-contact-row" key={contact.id}>
                              <strong>{contact.name || "Unnamed contact"}</strong>
                              <a href={`tel:${contact.phone}`}>{contact.phone}</a>
                            </div>
                          ))}
                        </div> : <p>No contacts are saved for this coordinator.</p>}
                      </article>
                    </div>
                  ) : tab === "Connected Clients" ? (
                    <div className="coordinator-tab-content">
                      <div className="connected-clients-heading">
                        <h3>Connected clients <span className="count-badge">{connectedClients.length}</span></h3>
                        <p>Clients currently assigned to {selectedDetail.idCard.name}</p>
                      </div>
                      {connectedClients.length ? (
                        <div className="connected-clients-grid">
                          {connectedClients.map((client) => (
                            <article className="document-card connected-client-card" key={client.id}>
                              <div className="connected-client-title">
                                <div className="connected-client-avatar">{String(client.name || "Client").split(" ").map((part) => part[0]).slice(0, 2).join("")}</div>
                                <div className="connected-client-identity">
                                  <h3>{client.name || "Unnamed client"}</h3>
                                  {client.userId && <span className="connected-client-id">{client.userId}</span>}
                                </div>
                                <StatusBadge value={client.proposalStatus ? client.proposalStatus.replace(/_/g, " ").replace(/^\w/, (character) => character.toUpperCase()) : "Unknown"} />
                              </div>
                              <div className="connected-client-details">
                                <p>Mobile <strong>{client.mobile || "Not provided"}</strong></p>
                                <p>Email <strong>{client.email || "Not provided"}</strong></p>
                                <p>City <strong>{client.city || "Not provided"}</strong></p>
                                <p>Proposal city <strong>{client.proposalCity || "Not provided"}</strong></p>
                                <p>Proposal location <strong>{client.proposalLocation || "Not provided"}</strong></p>
                                <p>Proposal type <strong>{client.proposalType || "Not provided"}</strong></p>
                                <p>Call status <strong>{client.callStatus ? client.callStatus.replace(/^\w/, (character) => character.toUpperCase()) : "Pending"}</strong></p>
                              </div>
                            </article>
                          ))}
                        </div>
                      ) : (
                        <div className="empty-state">No clients are currently connected to this coordinator.</div>
                      )}
                    </div>
                  ) : (
                    <div className="document-grid">
                      {documents.length ? documents.map((document) => {
                        const labels = {
                          signed_agreement: "Signed Agreement",
                          educational_certificate: "Educational Certificate",
                          gst_professional_certificate: "GST / Professional Certificate",
                        };
                        return (
                          <article className="document-card" key={document.id}>
                            <h3>{labels[document.type] || document.type}</h3>
                            <p>Status <StatusBadge value={document.status.replace(/^\w/, (character) => character.toUpperCase())} /></p>
                            {document.file?.originalName && <p>File <span>{document.file.originalName}</span></p>}
                            {document.reviewNote && <p>Review note <span>{document.reviewNote}</span></p>}
                            {document.file?.url && <a href={document.file.url} target="_blank" rel="noreferrer">Open document</a>}
                          </article>
                        );
                      }) : <div className="empty-state">No company documents have been uploaded.</div>}
                    </div>
                  )}
                </>
              ) : null}
            </>
          ) : (
            <div className="empty-state">{isLoading ? "Loading coordinators..." : "Select a coordinator to view their profile."}</div>
          )}
        </section>
      </div>
    </SearchablePage>
  );
}

function formatCallStatus(client) {
  if (client.callStatus === "done") return "Done";
  if (client.callStatus === "scheduled") {
    return client.callScheduledAt
      ? `Scheduled · ${new Date(client.callScheduledAt).toLocaleDateString()}`
      : "Scheduled";
  }
  if (client.callStatus === "due") return "Due";

  if (!client.callDueAt) return "Pending";
  const dueAt = new Date(client.callDueAt).getTime();
  if (!Number.isFinite(dueAt)) return "Pending";
  const daysUntilDue = Math.ceil((dueAt - Date.now()) / 86400000);
  if (daysUntilDue < 0) return `Overdue by ${Math.abs(daysUntilDue)} day${Math.abs(daysUntilDue) === 1 ? "" : "s"}`;
  if (daysUntilDue === 0) return "Due today";
  return `Due in ${daysUntilDue} day${daysUntilDue === 1 ? "" : "s"}`;
}

function LegacyClientsScreen() {
  const [query, setQuery] = useState("");
  const [notice, setNotice] = useState("");
  const [errorMessage, setErrorMessage] = useState("");
  const [rows, setRows] = useState([]);
  const [page, setPage] = useState(1);
  const [total, setTotal] = useState(0);
  const [isLoading, setIsLoading] = useState(true);
  const [savingId, setSavingId] = useState("");
  const [selectedClient, setSelectedClient] = useState(null);
  const [detailLoading, setDetailLoading] = useState(false);
  const previousSearch = useRef({ page, query });
  const refreshVersion = useAdminRefreshVersion(["clients"]);
  useEffect(() => {
    let isMounted = true;
    const searchChanged = previousSearch.current.page !== page
      || previousSearch.current.query !== query;
    previousSearch.current = { page, query };
    const timer = setTimeout(async () => {
      if (searchChanged) setIsLoading(true);
      setErrorMessage("");
      try {
        const searchQuery = query.trim()
          ? `&search=${encodeURIComponent(query.trim())}`
          : "";
        const response = await adminRequest(
          `admin/clients?page=${page}&limit=${CLIENT_PAGE_SIZE}${searchQuery}`,
        );
        if (!Array.isArray(response.items) || !Number.isFinite(response.total)) {
          throw new Error("The backend returned an invalid client list.");
        }
        if (isMounted) {
          setRows(response.items);
          setTotal(response.total);
          setErrorMessage("");
        }
      } catch (error) {
        if (isMounted) {
          setErrorMessage(getRequestError(error));
        }
      } finally {
        if (isMounted) setIsLoading(false);
      }
    }, 200);
    return () => {
      isMounted = false;
      clearTimeout(timer);
    };
  }, [page, query, refreshVersion]);

  const updateDirectDeal = async (client, status) => {
    if (savingId) return;
    setSavingId(client._id);
    setNotice("");
    setErrorMessage("");
    try {
      const directDeal = await adminRequest(
        `admin/clients/${encodeURIComponent(client._id)}/direct-deal`,
        {
          method: "PATCH",
          body: {
            status,
            incentiveReduced: status === "overlap",
          },
        },
      );
      setRows((current) => current.map((item) => (
        item._id === client._id ? { ...item, directDeal: directDeal.directDeal } : item
      )));
      setNotice(`${client.name}: direct-deal check saved.`);
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setSavingId("");
    }
  };

  const updateCallStatus = async (client, callStatus) => {
    if (savingId) return;
    setSavingId(client._id);
    setNotice("");
    setErrorMessage("");
    try {
      const result = await adminRequest(
        `admin/clients/${encodeURIComponent(client._id)}/call`,
        { method: "PATCH", body: { callStatus } },
      );
      setRows((current) => current.map((item) => (
        item._id === client._id
          ? { ...item, callStatus: result.callStatus, callScheduledAt: result.callScheduledAt }
          : item
      )));
      setNotice(`${client.name}: call status saved.`);
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setSavingId("");
    }
  };

  const changeSearch = (value) => {
    setQuery(value);
    setPage(1);
  };
  const totalPages = Math.max(1, Math.ceil(total / CLIENT_PAGE_SIZE));
  const setDirectDealFromInput = (client, event) => {
    void updateDirectDeal(client, event.target.value);
  };
  const setCallStatusFromInput = (client, event) => {
    void updateCallStatus(client, event.target.value);
  };
  const openClientDetail = async (client) => {
    setDetailLoading(true);
    setSelectedClient({ client });
    try {
      setSelectedClient(await adminRequest(`admin/clients/${encodeURIComponent(client._id)}`));
    } catch (error) {
      setErrorMessage(getRequestError(error));
      setSelectedClient(null);
    } finally {
      setDetailLoading(false);
    }
  };

  return (
    <SearchablePage page="clients" query={query} setQuery={changeSearch}>
      {notice && <div className="screen-notice" role="status">{notice}</div>}
      {errorMessage && <div className="screen-notice screen-notice--error" role="alert">{errorMessage}</div>}
      <section className="admin-card data-card">
        <div className="table-scroll">
          <table className="admin-table">
            <thead><tr><th>Client</th><th>Added by</th><th>Proposal city</th><th>Proposal location</th><th>Proposal type</th><th>Direct-deal check</th><th>15-day call</th></tr></thead>
            <tbody>{rows.map((item) => {
              const directDealStatus = item.directDeal?.status || "clear";
              return (
                <tr key={item._id}>
                  <td>
                    <button
                      type="button"
                      className="table-link"
                      onClick={() => void openClientDetail(item)}
                    >
                      <strong>{item.name}</strong>
                    </button>
                  </td>
                  <td>{item.coordinator?.fullName || "Direct client"}</td>
                  <td>{item.proposalCity || "—"}</td>
                  <td>{item.proposalLocation || "—"}</td>
                  <td>{item.proposalType || "—"}</td>
                  <td>
                    <select
                      className={`inline-select ${directDealStatus !== "clear" ? "inline-select--warning" : ""}`}
                      value={directDealStatus}
                      disabled={Boolean(savingId)}
                      onChange={(event) => setDirectDealFromInput(item, event)}
                      aria-label={`${item.name} direct deal check`}
                    >
                      <option value="clear">Clear</option>
                      <option value="overlap">Overlap - reduced incentive</option>
                      <option value="under_review">Under review</option>
                    </select>
                  </td>
                  <td>
                    <select
                      className="inline-select"
                      value={item.callStatus || "pending"}
                      disabled={Boolean(savingId)}
                      onChange={(event) => setCallStatusFromInput(item, event)}
                      aria-label={`${item.name} 15-day call status`}
                    >
                      <option value="pending">{formatCallStatus(item)}</option>
                      <option value="scheduled">Scheduled</option>
                      <option value="due">Due</option>
                      <option value="done">Done</option>
                    </select>
                  </td>
                </tr>
              );
            })}</tbody>
          </table>
          {isLoading && <div className="empty-state" role="status">Loading clients...</div>}
          {!isLoading && !rows.length && !errorMessage && <div className="empty-state">No clients found.</div>}
        </div>
        <div className="client-pagination">
          <span>{total ? `Showing ${(page - 1) * CLIENT_PAGE_SIZE + 1}–${Math.min(page * CLIENT_PAGE_SIZE, total)} of ${total}` : "No clients"}</span>
          <div>
            <button className="button button-outline" type="button" disabled={page <= 1 || isLoading} onClick={() => setPage((current) => current - 1)}>Previous</button>
            <span>Page {page} of {totalPages}</span>
            <button className="button button-outline" type="button" disabled={page >= totalPages || isLoading} onClick={() => setPage((current) => current + 1)}>Next</button>
          </div>
        </div>
      </section>
      {selectedClient && (
        <section className="admin-card client-detail-panel">
          <div className="client-detail-heading">
            <div>
              <h2>{selectedClient.client?.name || "Client details"}</h2>
              <span>{selectedClient.client?.city || "—"} · {selectedClient.client?.coordinator?.fullName || "Direct client"}</span>
            </div>
            <button className="button button-outline" type="button" onClick={() => setSelectedClient(null)}>Close</button>
          </div>
          {detailLoading ? (
            <div className="empty-state">Loading client details...</div>
          ) : (
            <div className="client-detail">
              <section>
                <h3>Client profile</h3>
                <dl>
                  <dt>Name</dt><dd>{selectedClient.client?.name || "—"}</dd>
                  <dt>Mobile</dt><dd>{selectedClient.client?.mobile || selectedClient.client?.user?.mobile || "—"}</dd>
                  <dt>Email</dt><dd>{selectedClient.client?.email || selectedClient.client?.user?.email || "—"}</dd>
                  <dt>City</dt><dd>{selectedClient.client?.city || "—"}</dd>
                  <dt>Added by</dt><dd>{selectedClient.client?.coordinator?.fullName || "Direct client"}</dd>
                </dl>
              </section>
              <section>
                <h3>Proposal details</h3>
                <dl>
                  <dt>Proposal city</dt><dd>{selectedClient.client?.proposalCity || "—"}</dd>
                  <dt>Proposal location</dt><dd>{selectedClient.client?.proposalLocation || "—"}</dd>
                  <dt>Proposal type</dt><dd>{selectedClient.client?.proposalType || "—"}</dd>
                  <dt>Status</dt><dd>{selectedClient.client?.proposalStatus || "—"}</dd>
                </dl>
              </section>
              <section className="client-detail-full">
                <h3>Saved contacts ({selectedClient.contacts?.length || 0})</h3>
                {selectedClient.contacts?.length
                  ? <div className="coordinator-contact-list">{selectedClient.contacts.map((contact) => (
                      <div className="coordinator-contact-row" key={contact.id}>
                        <strong>{contact.name || "Unnamed contact"}</strong>
                        <a href={`tel:${contact.phone}`}>{contact.phone}</a>
                      </div>
                    ))}</div>
                  : <p>No contacts recorded.</p>}
              </section>
              <section className="client-detail-full">
                <h3>Current location</h3>
                {selectedClient.client?.lastLocation?.latitude != null ? (
                  <>
                    <p className="current-location-row">
                      Coordinates <strong>{selectedClient.client.lastLocation.latitude}, {selectedClient.client.lastLocation.longitude}</strong>
                      <a href={`https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(`${selectedClient.client.lastLocation.latitude},${selectedClient.client.lastLocation.longitude}`)}`} target="_blank" rel="noreferrer">Open in Google Maps</a>
                    </p>
                    <iframe
                      className="coordinator-location-map"
                      title="Client current location on Google Maps"
                      src={`https://maps.google.com/maps?q=${encodeURIComponent(`${selectedClient.client.lastLocation.latitude},${selectedClient.client.lastLocation.longitude}`)}&z=15&output=embed`}
                      loading="lazy"
                      referrerPolicy="no-referrer-when-downgrade"
                    />
                  </>
                ) : <p>No registration location recorded.</p>}
              </section>
            </div>
          )}
        </section>
      )}
    </SearchablePage>
  );
}

function ClientsScreen() {
  const [query, setQuery] = useState("");
  const [rows, setRows] = useState([]);
  const [selectedId, setSelectedId] = useState("");
  const [selectedDetail, setSelectedDetail] = useState(null);
  const [tab, setTab] = useState("Profile");
  const [isLoading, setIsLoading] = useState(true);
  const [isDetailLoading, setIsDetailLoading] = useState(false);
  const [savingId, setSavingId] = useState("");
  const [accountAction, setAccountAction] = useState("");
  const [notice, setNotice] = useState("");
  const [errorMessage, setErrorMessage] = useState("");
  const refreshVersion = useAdminRefreshVersion(["clients"]);

  useEffect(() => {
    let isMounted = true;
    const loadClients = async () => {
      setIsLoading(true);
      setErrorMessage("");
      try {
        const response = await adminRequest("admin/clients?page=1&limit=100");
        if (!Array.isArray(response.items)) throw new Error("The backend returned an invalid client list.");
        if (isMounted) {
          setRows(response.items);
          setSelectedId((current) => response.items.some((item) => item._id === current)
            ? current
            : response.items[0]?._id || "");
        }
      } catch (error) {
        if (isMounted) setErrorMessage(getRequestError(error));
      } finally {
        if (isMounted) setIsLoading(false);
      }
    };
    void loadClients();
    return () => { isMounted = false; };
  }, [refreshVersion]);

  useEffect(() => {
    if (!selectedId) {
      setSelectedDetail(null);
      return;
    }
    let isMounted = true;
    setIsDetailLoading(true);
    adminRequest(`admin/clients/${encodeURIComponent(selectedId)}`)
      .then((detail) => { if (isMounted) setSelectedDetail(detail); })
      .catch((error) => { if (isMounted) setErrorMessage(getRequestError(error)); })
      .finally(() => { if (isMounted) setIsDetailLoading(false); });
    return () => { isMounted = false; };
  }, [selectedId, refreshVersion]);

  useEffect(() => {
    if (!selectedId || tab !== "Location") return undefined;

    let isMounted = true;
    const refreshLocation = async () => {
      try {
        const detail = await adminRequest(`admin/clients/${encodeURIComponent(selectedId)}`);
        if (isMounted) setSelectedDetail(detail);
      } catch {
        // Keep the previously loaded location if a refresh fails.
      }
    };

    const refreshTimer = window.setInterval(() => void refreshLocation(), 15000);
    return () => {
      isMounted = false;
      window.clearInterval(refreshTimer);
    };
  }, [selectedId, tab]);

  const updateDirectDeal = async (client, status) => {
    if (savingId) return;
    setSavingId(client._id);
    try {
      const result = await adminRequest(
        `admin/clients/${encodeURIComponent(client._id)}/direct-deal`,
        { method: "PATCH", body: { status, incentiveReduced: status === "overlap" } },
      );
      setRows((current) => current.map((item) => item._id === client._id
        ? { ...item, directDeal: result.directDeal }
        : item));
      setNotice(`${client.name}: direct-deal check saved.`);
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setSavingId("");
    }
  };

  const updateCallStatus = async (client, callStatus) => {
    if (savingId) return;
    setSavingId(client._id);
    try {
      const result = await adminRequest(
        `admin/clients/${encodeURIComponent(client._id)}/call`,
        { method: "PATCH", body: { callStatus } },
      );
      setRows((current) => current.map((item) => item._id === client._id
        ? { ...item, callStatus: result.callStatus, callScheduledAt: result.callScheduledAt }
        : item));
      setNotice(`${client.name}: call status saved.`);
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setSavingId("");
    }
  };

  const updateClientAccountStatus = async (status) => {
    if (!selected || !selectedDetail?.client?.user || accountAction) return;
    setAccountAction(status);
    setNotice("");
    setErrorMessage("");
    try {
      const result = await adminRequest(
        `admin/clients/${encodeURIComponent(selected._id)}/account-status`,
        { method: "PATCH", body: { status } },
      );
      setSelectedDetail((current) => current
        ? {
            ...current,
            client: {
              ...current.client,
              user: { ...current.client.user, status: result.status },
            },
          }
        : current);
      setNotice(`${selected.name}'s account is now ${result.status}.`);
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setAccountAction("");
    }
  };

  const deleteClient = async () => {
    if (!selected || accountAction) return;
    const confirmed = window.confirm(
      `Permanently delete ${selected.name}'s client account, contacts and saved files? This cannot be undone.`,
    );
    if (!confirmed) return;
    setAccountAction("delete");
    setNotice("");
    setErrorMessage("");
    try {
      const result = await adminRequest(
        `admin/clients/${encodeURIComponent(selected._id)}`,
        { method: "DELETE" },
      );
      setRows((current) => current.filter((item) => item._id !== selected._id));
      setSelectedDetail(null);
      setSelectedId("");
      setNotice(`${selected.name}'s account was permanently deleted.`);
      if (result.storageCleanupWarnings?.length) {
        setErrorMessage(result.storageCleanupWarnings.join(" "));
      }
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setAccountAction("");
    }
  };

  const filtered = rows.filter((item) =>
    `${item.name} ${item.city} ${item.proposalCity} ${item.proposalLocation}`
      .toLowerCase().includes(query.toLowerCase()),
  );
  const selected = rows.find((item) => item._id === selectedId);
  const client = selectedDetail?.client;
  const contacts = selectedDetail?.contacts || [];
  const location = client?.lastLocation;
  const tabs = ["Profile", "Proposal", "Contacts", "Location"];

  return (
    <SearchablePage page="clients" query={query} setQuery={setQuery}>
      {notice && <div className="screen-notice" role="status">{notice}</div>}
      {errorMessage && <div className="screen-notice screen-notice--error" role="alert">{errorMessage}</div>}
      <div className="coordinator-layout">
        <section className="admin-card coordinator-list">
          <label className="coordinator-filter">
            <input value={query} onChange={(event) => setQuery(event.target.value)} placeholder="Filter name, city or proposal" />
          </label>
          {isLoading ? <div className="empty-state" role="status">Loading clients...</div> : filtered.map((item) => (
            <button
              type="button"
              className={`coordinator-list-item ${selectedId === item._id ? "is-selected" : ""}`}
              key={item._id}
              onClick={() => { setSelectedId(item._id); setTab("Profile"); setNotice(""); }}
            >
              <span><strong>{item.name}</strong><small>{item.city || "—"} · {item.proposalType || "Client"}</small></span>
              <StatusBadge value={item.proposalStatus || "under_review"} />
            </button>
          ))}
          {!isLoading && !filtered.length && <div className="empty-state">No clients found.</div>}
        </section>

        <section className="admin-card coordinator-detail">
          {selected ? (
            <>
              <div className="coordinator-profile-head">
                <div className="coordinator-avatar">
                  {selected.name.split(" ").map((part) => part[0]).slice(0, 2).join("")}
                </div>
                <div className="coordinator-profile-copy">
                  <strong>{selected.name}</strong>
                  <span>{selected.city || "—"} · {selected.coordinator?.fullName || "Direct client"}</span>
                </div>
              </div>
              {isDetailLoading ? (
                <div className="empty-state" role="status">Loading client profile...</div>
              ) : selectedDetail ? (
                <>
                  <div className="screen-tabs" role="tablist">
                    {tabs.map((item) => (
                      <button type="button" role="tab" aria-selected={tab === item}
                        className={tab === item ? "is-active" : ""} key={item} onClick={() => setTab(item)}>
                        {item}
                      </button>
                    ))}
                  </div>
                  {tab === "Profile" ? (
                    <div className="document-grid">
                      <article className="document-card">
                        <h3>Client profile</h3>
                        <p>Name <strong>{client?.name || "Not provided"}</strong></p>
                        <p>Mobile <strong>{client?.mobile || client?.user?.mobile || "Not provided"}</strong></p>
                        <p>Email <strong>{client?.email || client?.user?.email || "Not provided"}</strong></p>
                        <p>City <strong>{client?.city || "Not provided"}</strong></p>
                        <p>Added by <strong>{client?.coordinator?.fullName || "Direct client"}</strong></p>
                      </article>
                      <article className="document-card">
                        <h3>Account checks</h3>
                        <p>Direct-deal <strong>{selected.directDeal?.status || "clear"}</strong></p>
                        <select
                          className="inline-select"
                          value={selected.directDeal?.status || "clear"}
                          disabled={Boolean(savingId)}
                          onChange={(event) => void updateDirectDeal(selected, event.target.value)}
                        >
                          <option value="clear">Clear</option>
                          <option value="overlap">Overlap - reduced incentive</option>
                          <option value="under_review">Under review</option>
                        </select>
                        <p>15-day call <strong>{formatCallStatus(selected)}</strong></p>
                        <select
                          className="inline-select"
                          value={selected.callStatus || "pending"}
                          disabled={Boolean(savingId)}
                          onChange={(event) => void updateCallStatus(selected, event.target.value)}
                        >
                          <option value="pending">{formatCallStatus(selected)}</option>
                          <option value="scheduled">Scheduled</option>
                          <option value="due">Due</option>
                          <option value="done">Done</option>
                        </select>
                      </article>
                      <article className="document-card">
                        <h3>Account access</h3>
                        <p>
                          Login status
                          <StatusBadge
                            value={client?.user?.status === "active" ? "Active" : "Disabled"}
                          />
                        </p>
                        {client?.user ? (
                          <>
                            <div className="account-management-actions">
                              <button
                                className="button button-outline"
                                type="button"
                                disabled={Boolean(accountAction)}
                                onClick={() => void updateClientAccountStatus(
                                  client.user.status === "active" ? "disabled" : "active",
                                )}
                              >
                                {accountAction === "active"
                                  ? "Activating..."
                                  : accountAction === "disabled"
                                    ? "Deactivating..."
                                    : client.user.status === "active"
                                      ? "Deactivate account"
                                      : "Activate account"}
                              </button>
                              <button
                                className="button button-danger"
                                type="button"
                                disabled={Boolean(accountAction)}
                                onClick={() => void deleteClient()}
                              >
                                {accountAction === "delete" ? "Deleting..." : "Delete account"}
                              </button>
                            </div>
                          </>
                        ) : (
                          <>
                            <p>No login account is linked to this client.</p>
                            <button
                              className="button button-danger"
                              type="button"
                              disabled={Boolean(accountAction)}
                              onClick={() => void deleteClient()}
                            >
                              {accountAction === "delete" ? "Deleting..." : "Delete client"}
                            </button>
                          </>
                        )}
                      </article>
                    </div>
                  ) : tab === "Proposal" ? (
                    <div className="coordinator-tab-content">
                      <article className="document-card">
                        <h3>Proposal details</h3>
                        <p>Proposal city <strong>{client?.proposalCity || "Not provided"}</strong></p>
                        <p>Proposal location <strong>{client?.proposalLocation || "Not provided"}</strong></p>
                        <p>Proposal type <strong>{client?.proposalType || "Not provided"}</strong></p>
                        <p>Proposal status <strong>{client?.proposalStatus || "Not provided"}</strong></p>
                      </article>
                    </div>
                  ) : tab === "Contacts" ? (
                    <div className="coordinator-tab-content">
                      <article className="document-card">
                        <h3>Saved contacts <span className="count-badge">{contacts.length}</span></h3>
                        {contacts.length ? (
                          <div className="coordinator-contact-list">
                            {contacts.map((contact) => (
                              <div className="coordinator-contact-row" key={contact.id}>
                                <strong>{contact.name || "Unnamed contact"}</strong>
                                <a href={`tel:${contact.phone}`}>{contact.phone}</a>
                              </div>
                            ))}
                          </div>
                        ) : <p>No contacts recorded.</p>}
                      </article>
                    </div>
                  ) : (
                    <div className="coordinator-tab-content">
                      <article className="document-card">
                        <h3>Client location</h3>
                        <p>City <strong>{client?.city || "Not provided"}</strong></p>
                        {location?.latitude != null ? (
                          <>
                            <p className="current-location-row">
                              Current location
                              <a href={`https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(`${location.latitude},${location.longitude}`)}`} target="_blank" rel="noreferrer">Open in Google Maps</a>
                            </p>
                            <iframe className="coordinator-location-map" title="Client current location"
                              src={`https://maps.google.com/maps?q=${encodeURIComponent(`${location.latitude},${location.longitude}`)}&z=15&output=embed`}
                              loading="lazy" referrerPolicy="no-referrer-when-downgrade" />
                          </>
                        ) : <p>No registration location recorded.</p>}
                        <span className={`status-badge ${client?.liveLocationSharingEnabled ? "status-badge--green" : ""}`}>
                          Live location {client?.liveLocationSharingEnabled ? "on" : "off"}
                        </span>
                      </article>
                    </div>
                  )}
                </>
              ) : <div className="empty-state">Client details could not be loaded.</div>}
            </>
          ) : <div className="empty-state">{isLoading ? "Loading clients..." : "Select a client to view their profile."}</div>}
        </section>
      </div>
    </SearchablePage>
  );
}

function SharesScreen() {
  const [query, setQuery] = useState("");
  const [requests, setRequests] = useState([]);
  const [page, setPage] = useState(1);
  const [total, setTotal] = useState(0);
  const [isLoading, setIsLoading] = useState(true);
  const [savingId, setSavingId] = useState("");
  const [notice, setNotice] = useState("");
  const [errorMessage, setErrorMessage] = useState("");
  const refreshVersion = useAdminRefreshVersion(["shares"]);
  useEffect(() => {
    let isMounted = true;
    const loadRequests = async () => {
      try {
        const response = await adminRequest(`admin/shares?status=pending&page=${page}&limit=${SHARE_PAGE_SIZE}`);
        if (!Array.isArray(response.items) || !Number.isFinite(response.total)) {
          throw new Error("The backend returned an invalid share request list.");
        }
        if (isMounted) {
          setRequests(response.items.map((item) => {
            const credentialNames = {
              gst: "GST",
              pan: "PAN",
              bank: "Bank A/C",
              profile: "Company Profile",
              agreement: "Agreement",
            };
            const coordinatorName = item.coordinator?.fullName;
            const isCoordinatorRequest = Boolean(coordinatorName && !item.client);
            const target = item.client?.name || (
              isCoordinatorRequest
                ? `${coordinatorName} (own account)`
                : "Unknown client"
            );
            const sharedItems = (item.items || [])
              .map((key) => credentialNames[key] || key)
              .join(" + ");
            const requester = item.coordinator?.fullName
              ? `${item.coordinator.fullName} (${item.coordinator.coordinatorCode || "—"})`
              : `${target} (independent client)`;
            return {
              id: item._id,
              requester,
              client: target,
              details: isCoordinatorRequest
                ? `Requests ${sharedItems || "company details"} for their own account`
                : item.coordinator
                ? `Requests ${sharedItems || "company details"} for ${target}`
                : `Requests ${sharedItems || "company details"} for their account`,
              time: formatRelativeTime(item.createdAt),
            };
          }));
          setTotal(response.total);
          setErrorMessage("");
        }
      } catch (error) {
        if (isMounted) {
          setErrorMessage(getRequestError(error));
        }
      } finally {
        if (isMounted) setIsLoading(false);
      }
    };
    void loadRequests();
    return () => {
      isMounted = false;
    };
  }, [page, refreshVersion]);

  const filtered = requests.filter((item) =>
    `${item.requester} ${item.client} ${item.details}`.toLowerCase().includes(query.toLowerCase()),
  );
  const totalPages = Math.max(1, Math.ceil(total / SHARE_PAGE_SIZE));
  const changeSearch = (value) => {
    setQuery(value);
    if (page !== 1) {
      setIsLoading(true);
      setPage(1);
    }
  };

  const decide = async (item, decision) => {
    if (savingId) return;
    setSavingId(item.id);
    setNotice("");
    setErrorMessage("");
    try {
      await adminRequest(
        `admin/shares/${encodeURIComponent(item.id)}/${decision}`,
        { method: "POST", body: {} },
      );
      setRequests((current) => current.filter((request) => request.id !== item.id));
      setTotal((current) => Math.max(0, current - 1));
      setNotice(`${decision === "approve" ? "Approved" : "Rejected"} the company information request for ${item.client}.`);
      if (requests.length === 1 && page > 1) {
        setIsLoading(true);
        setPage((current) => current - 1);
      }
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setSavingId("");
    }
  };

  return (
    <SearchablePage page="shares" query={query} setQuery={changeSearch}>
      {notice && <div className="screen-notice" role="status">{notice}</div>}
      {errorMessage && <div className="screen-notice screen-notice--error" role="alert">{errorMessage}</div>}
      <section className="admin-card data-card">
        <div className="card-heading"><h2>Pending requests</h2><span className="count-badge">{total} waiting</span></div>
        {isLoading ? <div className="empty-state" role="status">Loading share requests...</div> : filtered.length ? <div className="share-list">{filtered.map((item) => (
          <div className="share-row" key={item.id}>
            <div><strong>{item.requester}</strong><span>{item.details} · {item.time}</span></div>
            <div className="share-actions">
              <button className="button button-danger" type="button" disabled={Boolean(savingId)} onClick={() => decide(item, "reject")}>
                {savingId === item.id ? "Saving..." : "Reject"}
              </button>
              <button className="button button-primary" type="button" disabled={Boolean(savingId)} onClick={() => decide(item, "approve")}>
                {savingId === item.id ? "Saving..." : "Approve & Release"}
              </button>
            </div>
          </div>
        ))}</div> : <div className="empty-state">{errorMessage ? "Pending requests could not be loaded." : query ? "No pending requests match your search." : "No pending requests."}</div>}
        <div className="client-pagination">
          <span>{total ? `Showing ${(page - 1) * SHARE_PAGE_SIZE + 1}–${Math.min(page * SHARE_PAGE_SIZE, total)} of ${total}` : "No requests"}</span>
          <div>
            <button className="button button-outline" type="button" disabled={page <= 1 || isLoading || Boolean(savingId)} onClick={() => { setIsLoading(true); setPage((current) => current - 1); }}>Previous</button>
            <span>Page {page} of {totalPages}</span>
            <button className="button button-outline" type="button" disabled={page >= totalPages || isLoading || Boolean(savingId)} onClick={() => { setIsLoading(true); setPage((current) => current + 1); }}>Next</button>
          </div>
        </div>
      </section>
      <p className="info-footnote">Approved information is released to the requesting client or coordinator account.</p>
    </SearchablePage>
  );
}

function EmailAlertsScreen() {
  const [query, setQuery] = useState("");
  const [triggers, setTriggers] = useState([]);
  const [logs, setLogs] = useState([]);
  const [notice, setNotice] = useState("");
  const [errorMessage, setErrorMessage] = useState("");
  const [emailDeliveryConfigured, setEmailDeliveryConfigured] = useState(false);
  const [isLoading, setIsLoading] = useState(true);
  const [sendingKey, setSendingKey] = useState("");
  const normalizedQuery = query.toLowerCase();
  const refreshVersion = useAdminRefreshVersion(["emails"]);

  useEffect(() => {
    let isMounted = true;
    const load = async () => {
      try {
        const data = await fetchEmailAlertData();
        if (isMounted) {
          setTriggers(data.triggers);
          setEmailDeliveryConfigured(data.emailDeliveryConfigured);
          setLogs(data.logs);
          setErrorMessage("");
        }
      } catch (error) {
        if (isMounted) setErrorMessage(getRequestError(error));
      } finally {
        if (isMounted) setIsLoading(false);
      }
    };
    void load();
    return () => { isMounted = false; };
  }, [refreshVersion]);

  const filteredTriggers = triggers.filter((item) =>
    `${item.label} ${item.key}`.toLowerCase().includes(normalizedQuery),
  );
  const filteredLogs = logs.filter((item) =>
    `${item.recipientName} ${item.recipientEmail} ${item.subject} ${item.status}`
      .toLowerCase().includes(normalizedQuery),
  );

  const send = async (trigger) => {
    if (sendingKey || !emailDeliveryConfigured || trigger.count < 1) return;
    setSendingKey(trigger.key);
    setNotice("");
    setErrorMessage("");
    try {
      const result = await adminRequest(
        `admin/email/triggers/${encodeURIComponent(trigger.key)}/send`,
        { method: "POST" },
      );
      setNotice(`Email complete: ${result.sentCount} sent, ${result.failedCount} failed.`);
      try {
        const data = await fetchEmailAlertData();
        setTriggers(data.triggers);
        setEmailDeliveryConfigured(data.emailDeliveryConfigured);
        setLogs(data.logs);
      } catch (error) {
        setErrorMessage(`Email trigger completed but the latest delivery log could not be loaded: ${getRequestError(error)}`);
      }
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setSendingKey("");
    }
  };

  return (
    <SearchablePage page="email" query={query} setQuery={setQuery}>
      {notice && <div className="screen-notice" role="status">{notice}</div>}
      {errorMessage && <div className="screen-notice screen-notice--error" role="alert">{errorMessage}</div>}
      <div className="email-grid">
        <section className="admin-card">
          <div className="card-heading"><h2>Email reminders</h2><span className={`status-badge ${emailDeliveryConfigured ? "status-badge--green" : "status-badge--red"}`}>{emailDeliveryConfigured ? "SMTP ready" : "SMTP not configured"}</span></div>
          {isLoading ? <div className="empty-state" role="status">Loading email triggers...</div> : <div className="trigger-list">{filteredTriggers.map((item) => (
            <div className="trigger-row" key={item.key}>
              <div><strong>{item.label}</strong><span>{item.count} recipient{item.count === 1 ? "" : "s"} with an email address</span></div>
              <button className="button button-success" type="button" disabled={!emailDeliveryConfigured || item.count === 0 || Boolean(sendingKey)} onClick={() => send(item)}>
                {sendingKey === item.key ? "Sending..." : `Email all (${item.count})`}
              </button>
            </div>
          ))}{!filteredTriggers.length && <div className="empty-state">{errorMessage ? "Email triggers could not be loaded." : "No email triggers match your search."}</div>}</div>}
        </section>
        <section className="admin-card">
          <div className="card-heading"><h2>Email delivery log</h2></div>
          <div className="delivery-list">{filteredLogs.map((item) => (
            <div className="delivery-row" key={item._id}>
              <span><strong>{item.recipientName || item.recipientEmail}</strong> · {item.subject}<small>{item.recipientEmail} · {formatRelativeTime(item.createdAt)}</small></span>
              <StatusBadge value={item.status.replace(/^\w/, (character) => character.toUpperCase())} />
            </div>
          ))}{!filteredLogs.length && <div className="empty-state">{isLoading ? "Loading email delivery log..." : "No email deliveries match your search."}</div>}</div>
        </section>
      </div>
    </SearchablePage>
  );
}

function SettingsScreen() {
  const [query, setQuery] = useState("");
  const [notice, setNotice] = useState("");
  const [errorMessage, setErrorMessage] = useState("");
  const [states, setStates] = useState([]);
  const [rules, setRules] = useState({
    maxOperatingStates: DEFAULT_ADMIN_SETTINGS.maxOperatingStates,
    conferenceCallDays: DEFAULT_ADMIN_SETTINGS.conferenceCallDays,
  });
  const [draft, setDraft] = useState("");
  const [isLoading, setIsLoading] = useState(true);
  const [savingKey, setSavingKey] = useState("");
  const matches = (label) => String(label).toLowerCase().includes(query.toLowerCase());
  const refreshVersion = useAdminRefreshVersion(["settings"]);

  useEffect(() => {
    let isMounted = true;
    const loadSettings = async () => {
      try {
        const response = await adminRequest("admin/settings");
        const settings = { ...DEFAULT_ADMIN_SETTINGS, ...(response.settings || {}) };
        if (!Array.isArray(settings.allowedStates)) {
          throw new Error("The backend returned invalid server settings.");
        }
        if (isMounted) {
          setStates(settings.allowedStates);
          setRules({
            maxOperatingStates: settings.maxOperatingStates,
            conferenceCallDays: settings.conferenceCallDays,
          });
          setErrorMessage("");
        }
      } catch (error) {
        if (isMounted) setErrorMessage(getRequestError(error));
      } finally {
        if (isMounted) setIsLoading(false);
      }
    };
    void loadSettings();
    return () => {
      isMounted = false;
    };
  }, [refreshVersion]);

  const addValue = async (field, values, setValues) => {
    if (savingKey || isLoading) return;
    const nextValue = draft.trim();
    if (!nextValue) {
      setNotice("");
      setErrorMessage("Enter a value before adding it.");
      return;
    }
    const exists = values.some((value) => String(value).toLowerCase() === nextValue.toLowerCase());
    if (exists) {
      setNotice("");
      setErrorMessage(`${nextValue} is already in this list.`);
      return;
    }

    setSavingKey("state");
    setNotice("");
    setErrorMessage("");
    try {
      const response = await adminRequest("admin/settings", {
        method: "PATCH",
        body: { [field]: [...values, nextValue] },
      });
      if (!Array.isArray(response.settings?.[field])) {
        throw new Error("The backend did not confirm the saved setting.");
      }
      setValues(response.settings[field]);
      setDraft("");
      setNotice(`${nextValue} added to allowed states.`);
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setSavingKey("");
    }
  };

  const removeValue = async (field, values, setValues, value) => {
    if (savingKey || isLoading) return;
    if (values.length <= 1) {
      setNotice("");
      setErrorMessage("At least one option must remain in each list.");
      return;
    }

    setSavingKey("state");
    setNotice("");
    setErrorMessage("");
    try {
      const response = await adminRequest("admin/settings", {
        method: "PATCH",
        body: { [field]: values.filter((item) => item !== value) },
      });
      if (!Array.isArray(response.settings?.[field])) {
        throw new Error("The backend did not confirm the updated setting.");
      }
      setValues(response.settings[field]);
      setNotice(`${value} removed from allowed states. Existing records are unchanged.`);
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setSavingKey("");
    }
  };

  return (
    <SearchablePage page="settings" query={query} setQuery={setQuery}>
      {notice && <div className="screen-notice" role="status">{notice}</div>}
      {errorMessage && <div className="screen-notice screen-notice--error" role="alert">{errorMessage}</div>}
      {isLoading && <div className="empty-state" role="status">Loading server settings...</div>}
      <div className="settings-grid">
        <SettingsChipCard title="Allowed states" values={states.filter(matches)} totalCount={states.length} draft={draft} onDraft={setDraft} onAdd={() => addValue("allowedStates", states, setStates)} onRemove={(value) => removeValue("allowedStates", states, setStates, value)} disabled={isLoading || Boolean(savingKey)} saving={savingKey === "state"} />
        <section className="admin-card rules-card">
          <div className="card-heading"><h2>Rules</h2></div>
          <div className="rule-row"><span>Max operating states per coordinator</span><strong>{rules.maxOperatingStates}</strong></div>
          <div className="rule-row"><span>Conference call after client registration</span><strong>{rules.conferenceCallDays} days</strong></div>
          <div className="rule-row"><span>Sharing company details</span><StatusBadge value="Admin approval" /></div>
        </section>
      </div>
      <CompanyInformationSettings query={query} />
    </SearchablePage>
  );
}

const COMPANY_INFORMATION_TYPES = [
  { key: "gst", label: "Company GST", coordinatorCanRequest: true },
  { key: "pan", label: "Company PAN", coordinatorCanRequest: true },
  { key: "bank", label: "Company Bank Details", coordinatorCanRequest: false },
  { key: "profile", label: "Company Profile", coordinatorCanRequest: true },
  { key: "agreement", label: "Company Agreement", coordinatorCanRequest: true },
];

function CompanyInformationSettings({ query }) {
  const [items, setItems] = useState([]);
  const [selectedFiles, setSelectedFiles] = useState({});
  const [isLoading, setIsLoading] = useState(true);
  const [savingKey, setSavingKey] = useState("");
  const [notice, setNotice] = useState("");
  const [errorMessage, setErrorMessage] = useState("");
  const refreshVersion = useAdminRefreshVersion(["credentials"]);

  useEffect(() => {
    let isMounted = true;
    const loadCredentials = async () => {
      try {
        const response = await adminRequest("admin/company-credentials");
        if (!Array.isArray(response.items)) {
          throw new Error("The backend returned invalid company information.");
        }
        const savedByKey = new Map(response.items.map((item) => [item.key, item]));
        if (isMounted) {
          setItems(COMPANY_INFORMATION_TYPES.map((definition) => ({
            ...definition,
            ...savedByKey.get(definition.key),
            file: savedByKey.get(definition.key)?.file || null,
          })));
          setErrorMessage("");
        }
      } catch (error) {
        if (isMounted) setErrorMessage(getRequestError(error));
      } finally {
        if (isMounted) setIsLoading(false);
      }
    };
    void loadCredentials();
    return () => {
      isMounted = false;
    };
  }, [refreshVersion]);

  const saveCredential = async (event, credential) => {
    event.preventDefault();
    if (savingKey) return;
    const form = event.currentTarget;
    const formData = new FormData();
    formData.append("label", credential.label.trim());
    formData.append("coordinatorCanRequest", String(credential.coordinatorCanRequest));
    if (selectedFiles[credential.key]) {
      formData.append("file", selectedFiles[credential.key]);
    }

    setSavingKey(credential.key);
    setNotice("");
    setErrorMessage("");
    try {
      const saved = await adminRequest(
        `admin/company-credentials/${encodeURIComponent(credential.key)}`,
        { method: "PUT", body: formData },
      );
      setItems((current) => current.map((item) => item.key === credential.key
        ? { ...item, ...saved, file: saved.file || null }
        : item));
      setSelectedFiles((current) => {
        const next = { ...current };
        delete next[credential.key];
        return next;
      });
      form.reset();
      setNotice(`${credential.label} saved.`);
    } catch (error) {
      setErrorMessage(getRequestError(error));
    } finally {
      setSavingKey("");
    }
  };

  const normalizedQuery = query.trim().toLowerCase();
  const visibleItems = items.filter((item) =>
    `${item.key} ${item.label}`.toLowerCase().includes(normalizedQuery),
  );

  return (
    <section className="admin-card company-information-card">
      <div className="card-heading">
        <h2>Company information</h2>
        <span className="info-footnote">Admin approval is required before eligible requests release a document.</span>
      </div>
      {notice && <div className="screen-notice" role="status">{notice}</div>}
      {errorMessage && <div className="screen-notice screen-notice--error" role="alert">{errorMessage}</div>}
      {isLoading ? (
        <div className="empty-state" role="status">Loading company information...</div>
      ) : visibleItems.length ? (
        <div className="company-information-list">
          {visibleItems.map((credential) => {
            const isSaving = savingKey === credential.key;
            const selectedFile = selectedFiles[credential.key];
            return (
              <form
                className="company-information-row"
                key={credential.key}
                onSubmit={(event) => void saveCredential(event, credential)}
              >
                <div className="company-information-title">
                  <strong>{credential.label}</strong>
                  <span>{credential.key.toUpperCase()}</span>
                </div>
                <label className="company-information-label">
                  Display name
                  <input
                    value={credential.label}
                    maxLength={120}
                    required
                    disabled={Boolean(savingKey)}
                    onChange={(event) => setItems((current) => current.map((item) =>
                      item.key === credential.key
                        ? { ...item, label: event.target.value }
                        : item,
                    ))}
                  />
                </label>
                <label className="company-information-file">
                  Document (PDF, DOCX, JPG or PNG; max 5 MB)
                  <input
                    type="file"
                    accept=".pdf,.docx,.jpg,.jpeg,.png"
                    disabled={Boolean(savingKey)}
                    onChange={(event) => setSelectedFiles((current) => ({
                      ...current,
                      [credential.key]: event.target.files?.[0] || null,
                    }))}
                  />
                  <small>
                    {selectedFile?.name || credential.file?.originalName || "No document uploaded"}
                  </small>
                </label>
                <label className="company-information-request">
                  <input
                    type="checkbox"
                    checked={credential.coordinatorCanRequest}
                    disabled={Boolean(savingKey) || credential.key === "bank"}
                    onChange={(event) => setItems((current) => current.map((item) =>
                      item.key === credential.key
                        ? { ...item, coordinatorCanRequest: event.target.checked }
                        : item,
                    ))}
                  />
                  <span>
                    Allow request by coordinator or independent client
                    {credential.key === "bank" && (
                      <small className="company-information-restriction">
                        Bank details cannot be shared.
                      </small>
                    )}
                  </span>
                </label>
                <button className="button button-primary" type="submit" disabled={Boolean(savingKey)}>
                  {isSaving ? "Saving..." : "Save"}
                </button>
              </form>
            );
          })}
        </div>
      ) : (
        <div className="empty-state">No company information matches your search.</div>
      )}
    </section>
  );
}

function SettingsChipCard({ title, values, totalCount, draft, onDraft, onAdd, onRemove, disabled = false, saving = false }) {
  return (
    <section className="admin-card settings-chip-card">
      <div className="card-heading"><h2>{title}</h2></div>
      <div className="settings-card-body">
        <div className="chip-list">{values.map((item) => (
          <span className="option-chip" key={item}>
            {item}
            <button
              className="option-chip-remove"
              type="button"
              aria-label={`Remove ${item} from ${title}`}
              title={totalCount <= 1 ? `At least one ${title.toLowerCase()} must remain` : `Remove ${item}`}
              disabled={disabled || totalCount <= 1}
              onClick={() => onRemove(item)}
            >
              ×
            </button>
          </span>
        ))}</div>
        <form className="add-option-form" onSubmit={(event) => { event.preventDefault(); onAdd(); }}>
          <input value={draft} type="text" disabled={disabled} onChange={(event) => onDraft(event.target.value)} aria-label={`New ${title.toLowerCase()}`} placeholder="New option" />
          <button className="button button-primary" type="submit" disabled={disabled}>{saving ? "Saving..." : "+ Add"}</button>
        </form>
      </div>
    </section>
  );
}

function FormInput({ label, value, onChange, required = false, type = "text" }) {
  return <div className="form-field"><label>{label}</label><input type={type} value={value} onChange={(event) => onChange(event.target.value)} required={required} /></div>;
}

function StatusBadge({ value }) {
  const tone = ["Verified", "Uploaded", "OTP Verified", "Read", "Delivered", "Sent", "Clear", "Admin approval"].includes(value)
    ? "green"
    : value === "Failed"
      ? "red"
      : ["Queued", "Pending"].includes(value)
        ? "blue"
        : value === "Missing" ? "" : "yellow";
  return <span className={`status-badge ${tone ? `status-badge--${tone}` : ""}`}>{value}</span>;
}

export default function AdminScreen({ page }) {
  switch (page) {
    case "referrals": return <ReferralScreen />;
    case "coordinators": return <CoordinatorScreen />;
    case "clients": return <ClientsScreen />;
    case "shares": return <SharesScreen />;
    case "email": return <EmailAlertsScreen />;
    case "settings": return <SettingsScreen />;
    default: return null;
  }
}
