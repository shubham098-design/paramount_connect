export const ADMIN_DATA_REFRESH_EVENT = "admin-data-refresh";

export function dispatchAdminDataRefresh(resources) {
  window.dispatchEvent(new CustomEvent(ADMIN_DATA_REFRESH_EVENT, {
    detail: resources ? { resources } : {},
  }));
}
