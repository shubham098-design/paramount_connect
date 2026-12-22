import { useEffect } from "react";
import { useNavigate } from "react-router-dom";
import {
  SessionExpiredError,
  streamAdminEvents,
} from "../services/api";
import { dispatchAdminDataRefresh } from "../services/adminDataRefresh";

export default function useAdminChangeEvents(enabled = true) {
  const navigate = useNavigate();

  useEffect(() => {
    if (!enabled) return undefined;
    const controller = new AbortController();
    let reconnectTimer;
    let retryCount = 0;

    const scheduleReconnect = () => {
      const delay = Math.min(30000, 1000 * (2 ** retryCount));
      retryCount += 1;
      reconnectTimer = window.setTimeout(() => void connect(), delay);
    };

    const connect = async () => {
      try {
        await streamAdminEvents((event) => {
          if (event.type === "change" && Array.isArray(event.resources)) {
            retryCount = 0;
            dispatchAdminDataRefresh(event.resources);
          } else if (event.type === "error") {
            console.error("MongoDB live updates are unavailable.");
          }
        }, controller.signal);
        if (!controller.signal.aborted) scheduleReconnect();
      } catch (error) {
        if (controller.signal.aborted) return;
        if (error instanceof SessionExpiredError) {
          navigate("/login", { replace: true });
          return;
        }
        console.error("Admin live update connection failed.", error);
        scheduleReconnect();
      }
    };

    void connect();
    return () => {
      controller.abort();
      window.clearTimeout(reconnectTimer);
    };
  }, [enabled, navigate]);
}
