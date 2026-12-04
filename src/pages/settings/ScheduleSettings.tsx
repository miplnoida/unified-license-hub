import { Navigate } from 'react-router-dom';

/**
 * Working days and public holidays are kept in one place: the Business
 * Calendar of the SLA manager, which stores them and feeds deadline
 * calculations. This address is kept so old links still land there.
 */
export default function ScheduleSettings() {
  return <Navigate to="/admin/sla-manager?tab=calendar" replace />;
}
