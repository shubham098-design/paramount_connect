import { useEffect, useState } from "react";
import { ADMIN_DATA_REFRESH_EVENT } from "../services/adminDataRefresh";

export default function useAdminRefreshVersion(resources) {
  const [version, setVersion] = useState(0);
  const resourceFilter = Array.isArray(resources) ? resources.join("\0") : resources;

  useEffect(() => {
    const interestedResources = resourceFilter
      ? resourceFilter.split("\0")
      : null;
    const refresh = (event) => {
      const changedResources = event.detail?.resources;
      if (
        interestedResources
        && Array.isArray(changedResources)
        && !changedResources.some((resource) => interestedResources.includes(resource))
      ) {
        return;
      }
      setVersion((current) => current + 1);
    };
    window.addEventListener(ADMIN_DATA_REFRESH_EVENT, refresh);
    return () => window.removeEventListener(ADMIN_DATA_REFRESH_EVENT, refresh);
  }, [resourceFilter]);

  return version;
}
