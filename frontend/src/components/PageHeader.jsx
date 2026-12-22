import { Search } from "lucide-react";

export default function PageHeader({
  title,
  subtitle,
  searchValue,
  onSearchChange,
  searchPlaceholder = "Search coordinators or clients",
  onIssueReferral,
}) {
  return (
    <header className="page-header">
      <div className="page-heading-copy">
        <h1>{title}</h1>
        <p>{subtitle}</p>
      </div>
      <div className="page-header-actions">
        <label className="admin-search">
          <Search size={15} aria-hidden="true" />
          <input
            type="search"
            value={searchValue}
            onChange={(event) => onSearchChange?.(event.target.value)}
            placeholder={searchPlaceholder}
            aria-label={searchPlaceholder}
          />
        </label>
        {onIssueReferral && (
          <button
            type="button"
            className="button button-primary"
            onClick={onIssueReferral}
          >
            + Issue Referral Code
          </button>
        )}
      </div>
    </header>
  );
}
