import { BrowserRouter, Routes, Route, Outlet } from "react-router-dom";
import Layout from "./components/Layout";

import LoginPage from "./features/auth/LoginPage";
import DashboardPage from "./features/dashboard/DashboardPage";

import NotFound from "./components/NotFound";
import AdminScreen from "./features/admin/AdminScreen";
import ProtectedRoute from "./components/ProtectedRoute";

export default function App() {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/" element={<LoginPage />} />
        <Route path="/login" element={<LoginPage />} />

        <Route
          element={
            <ProtectedRoute>
              <Layout><Outlet /></Layout>
            </ProtectedRoute>
          }
        >
          <Route path="/dashboard" element={<DashboardPage />} />
          <Route path="/referrals" element={<AdminScreen page="referrals" />} />
          <Route path="/coordinators" element={<AdminScreen page="coordinators" />} />
          <Route path="/clients" element={<AdminScreen page="clients" />} />
          <Route path="/shares" element={<AdminScreen page="shares" />} />
          <Route path="/email-alerts" element={<AdminScreen page="email" />} />
          <Route path="/settings" element={<AdminScreen page="settings" />} />
        </Route>

        <Route path="*" element={<NotFound />} />
      </Routes>
    </BrowserRouter>
  );
}
