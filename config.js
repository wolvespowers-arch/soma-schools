
/* =========================================
   SOMA SCHOOLS
   CENTRAL APPLICATION CONFIGURATION
   File: js/config.js
========================================= */

/*
  SUPABASE CONNECTION

  Keep your existing Supabase publishable key.
  Never put a Supabase secret or service-role
  key in this frontend file.
*/

export const SUPABASE_CONFIG = {
  url: "https://frwotbumbbpwqogrolhh.supabase.co",

  // Replace this placeholder with your existing
  // Supabase publishable key (sb_publishable_...).
  anonKey: "sb_publishable_W827UkgAEIg_lbVso_eLXg_UKnP_m4e"
};


/* =========================================
   APPLICATION SETTINGS
========================================= */

export const APP_CONFIG = {
  name: "Soma Schools",

  assistantName: "Soma AI",

  tagline: "Smarter Assessments. Better Learning.",

  country: "Uganda",

  countryCode: "UG",

  currency: "UGX",

  timezone: "Africa/Kampala",

  language: "en",

  version: "1.1.0",

  environment: "production"
};


/* =========================================
   APPLICATION ROUTES
========================================= */

export const APP_ROUTES = {
  login: "login",
  register: "register",
  dashboard: "dashboard",
  schoolSetup: "school-setup",
  academics: "academics",
  assessments: "assessments",
  attendance: "attendance",
  reports: "reports",
  students: "students",
  teachers: "teachers",
  settings: "settings"
};


/* =========================================
   USER ROLES
========================================= */

export const USER_ROLES = {
  OWNER: "owner",
  SCHOOL_ADMIN: "school_admin",
  HEAD_TEACHER: "head_teacher",
  TEACHER: "teacher"
};


/* =========================================
   EDUCATION LEVELS
========================================= */

export const EDUCATION_LEVELS = {
  NURSERY: "nursery",
  PRIMARY: "primary",
  SECONDARY: "secondary"
};
