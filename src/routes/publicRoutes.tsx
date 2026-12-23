import { Route, Navigate } from 'react-router-dom';
import { lazyWithRetry as lazy } from '@/lib/lazyWithRetry';
import { P } from '@/routes/routeHelpers';

const Index = lazy(() => import('@/pages/Index'));
const Login = lazy(() => import('@/pages/Login'));
const Register = lazy(() => import('@/pages/Register'));
const ForgotPassword = lazy(() => import('@/pages/ForgotPassword'));
const ResetPassword = lazy(() => import('@/pages/ResetPassword'));
const NotFound = lazy(() => import('@/pages/NotFound'));
const RegistrationSuccess = lazy(() => import('@/pages/registration/RegistrationSuccess'));
const RegistrationPortal = lazy(() => import('@/pages/registration/RegistrationPortal'));
const PreLicenseeRegistration = lazy(() => import('@/pages/registration/PreLicenseeRegistration'));
const UpdateRegistrationRedirect = lazy(() => import('@/routes/UpdateRegistrationRedirect'));
const PublicRegistry = lazy(() => import('@/pages/public/PublicRegistry'));
const PublicLicensees = lazy(() => import('@/pages/public/PublicLicensees'));
const PublicLicenseeDetail = lazy(() => import('@/pages/public/PublicLicenseeDetail'));
const PublicEnforcement = lazy(() => import('@/pages/public/PublicEnforcement'));
const PublicEntityRegister = lazy(() => import('@/pages/public/PublicEntityRegister'));
const PublicEntityDetail = lazy(() => import('@/pages/public/PublicEntityDetail'));
const EntityIdentification = lazy(() => import('@/pages/registration/EntityIdentification'));
const AuthorityPendingPage = lazy(() => import('@/pages/registration/AuthorityPendingPage'));
const UserAccountStep = lazy(() => import('@/pages/registration/UserAccountStep'));
const LegacyRegisterRedirect = lazy(() => import('@/routes/LegacyRegisterRedirect'));
const DeclarationLanding = lazy(() => import('@/pages/public/DeclarationLanding'));
const PublicComplaintIntake = lazy(() => import('@/pages/public/PublicComplaintIntake'));
const PublicComplaintTracking = lazy(() => import('@/pages/PublicComplaintTracking'));

const LicenseeServices = lazy(() => import('@/pages/public/LicenseeServices'));
const LicenseeServiceDetail = lazy(() => import('@/pages/public/LicenseeServiceDetail'));
const ApplicantGuidance = lazy(() => import('@/pages/public/ApplicantGuidance'));
const PublicGuidance = lazy(() => import('@/pages/public/PublicGuidance'));
const PublicHelp = lazy(() => import('@/pages/public/PublicHelp'));
const OAuthConsent = lazy(() => import('@/pages/OAuthConsent'));
const PolicyPage = lazy(() => import('@/pages/public/PolicyPage'));


export const publicRoutes = (
  <>
    <Route path="/" element={<Index />} />
    <Route path="/login" element={<Login />} />
    <Route path="/.lovable/oauth/consent" element={<OAuthConsent />} />
    {/* /register is the public registration DECISION page — it renders the
        governed journeys from registration_journey_types and is not itself a
        journey. Existing users editing or resubmitting a registration must use
        /registration/portal — never /register. */}
    <Route path="/register" element={<Register />} />
    {/* FORM_FIRST — New Applicant Registration (canonical new-registration form). */}
    <Route path="/register/applicant" element={<PreLicenseeRegistration />} />
    {/* ENTITY_FIRST — Connect to an Existing Entity. */}
    <Route path="/register/entity" element={<EntityIdentification />} />
    {/* Shared prerequisite for either journey: user account + email verification. */}
    <Route path="/register/account" element={<UserAccountStep />} />
    {/* Resume route returned by onboarding_request_membership_by_token when
        authority has been requested but not yet approved. */}
    <Route path="/register/authority-pending" element={<AuthorityPendingPage />} />
    {/* Compatibility alias only: the old all-in-one route now resolves to the
        canonical FORM_FIRST route. Not a third active workflow. */}
    <Route path="/register/legacy" element={<LegacyRegisterRedirect />} />
    {/* Backward compatibility: legacy nested route redirects to canonical /register */}
    <Route path="/registration/pre-licensee" element={<Navigate to="/register" replace />} />
    <Route path="/registration/success" element={<RegistrationSuccess />} />
    {/* Legacy portal resolves immediately to the update form; it must not show
        generic pre-licensee form cards during resubmission. */}
    <Route path="/registration/portal" element={<P><RegistrationPortal /></P>} />
    <Route path="/registration/portal/form/:formId" element={<P><UpdateRegistrationRedirect /></P>} />
    {/* Canonical update/edit/resubmission flow. */}
    <Route path="/update-registration-form" element={<P><PreLicenseeRegistration mode="update" /></P>} />
    <Route path="/update-registration-form/:registrationId" element={<P><UpdateRegistrationRedirect /></P>} />
    <Route path="/registration/update/:registrationId" element={<P><PreLicenseeRegistration mode="update" /></P>} />
    <Route path="/forgot-password" element={<ForgotPassword />} />
    <Route path="/reset-password" element={<ResetPassword />} />
    {/* Public licensee-facing service information (no confidential data). */}
    <Route path="/licensee-services" element={<LicenseeServices />} />
    <Route path="/licensee-services/:slug" element={<LicenseeServiceDetail />} />
    <Route path="/applicants" element={<ApplicantGuidance />} />
    <Route path="/guidance" element={<PublicGuidance />} />
    <Route path="/help" element={<PublicHelp />} />
    {/* Managed legal pages: content comes from Settings → Content Management. */}
    <Route path="/privacy-policy" element={<PolicyPage pageKey="privacy_policy" />} />
    <Route path="/terms-and-conditions" element={<PolicyPage pageKey="terms_conditions" />} />
    <Route path="/privacy" element={<Navigate to="/privacy-policy" replace />} />
    <Route path="/terms" element={<Navigate to="/terms-and-conditions" replace />} />
    <Route path="/registry" element={<PublicRegistry />} />
    <Route path="/registry/licensees" element={<PublicLicensees />} />
    <Route path="/registry/licensees/:id" element={<PublicLicenseeDetail />} />
    <Route path="/registry/enforcement" element={<PublicEnforcement />} />
    <Route path="/registry/entities" element={<PublicEntityRegister />} />
    <Route path="/registry/entities/:slug" element={<PublicEntityDetail />} />
    <Route path="/declaration/:token" element={<DeclarationLanding />} />
    {/* Truly public complaint tracking: reference + email, no account required. */}
    <Route path="/track/complaint" element={<PublicComplaintTracking />} />

    {/* Public consumer market-conduct complaint intake (no account required). */}
    <Route path="/complaints/file" element={<PublicComplaintIntake />} />
    <Route path="/complaints/submit" element={<Navigate to="/complaints/file" replace />} />
    <Route path="/complaints/new" element={<Navigate to="/complaints/file" replace />} />
    <Route path="/submit-complaint" element={<Navigate to="/complaints/file" replace />} />
    <Route path="*" element={<NotFound />} />
  </>
);
