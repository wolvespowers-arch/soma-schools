
/* =========================================
   SOMA SCHOOLS
   AUTHENTICATION MANAGEMENT
   File: js/auth.js
========================================= */

import { supabase, isSupabaseReady } from "./supabase.js";


/* =========================================
   CONFIGURATION CHECK
========================================= */

function ensureSupabase() {
  if (!isSupabaseReady || !supabase) {
    throw new Error(
      "Soma Schools is not connected to Supabase. Check js/config.js."
    );
  }
}


/* =========================================
   REGISTER NEW ACCOUNT
========================================= */

export async function register({
  fullName,
  email,
  password
}) {
  ensureSupabase();

  const name = String(fullName || "").trim();
  const normalizedEmail = String(email || "")
    .trim()
    .toLowerCase();

  if (!name) {
    throw new Error("Please enter your full name.");
  }

  if (!normalizedEmail) {
    throw new Error("Please enter your email address.");
  }

  if (!password || password.length < 8) {
    throw new Error(
      "Your password must contain at least 8 characters."
    );
  }

  const { data, error } = await supabase.auth.signUp({
    email: normalizedEmail,
    password,
    options: {
      data: {
        full_name: name
      }
    }
  });

  if (error) {
    throw error;
  }

  return {
    user: data.user,
    session: data.session,
    confirmationRequired: !data.session
  };
}


/* =========================================
   LOGIN
========================================= */

export async function login({
  email,
  password
}) {
  ensureSupabase();

  const normalizedEmail = String(email || "")
    .trim()
    .toLowerCase();

  if (!normalizedEmail || !password) {
    throw new Error(
      "Enter your email address and password."
    );
  }

  const { data, error } =
    await supabase.auth.signInWithPassword({
      email: normalizedEmail,
      password
    });

  if (error) {
    throw error;
  }

  return {
    user: data.user,
    session: data.session
  };
}


/* =========================================
   LOGOUT
========================================= */

export async function logout() {
  ensureSupabase();

  const { error } = await supabase.auth.signOut();

  if (error) {
    throw error;
  }

  return true;
}


/* =========================================
   PASSWORD RECOVERY
========================================= */

export async function resetPassword(email) {
  ensureSupabase();

  const normalizedEmail = String(email || "")
    .trim()
    .toLowerCase();

  if (!normalizedEmail) {
    throw new Error("Enter your email address.");
  }

  const { error } = await supabase.auth
    .resetPasswordForEmail(normalizedEmail, {
      redirectTo: `${window.location.origin}/`
    });

  if (error) {
    throw error;
  }

  return true;
}


/* =========================================
   UPDATE PASSWORD
========================================= */

export async function updatePassword(newPassword) {
  ensureSupabase();

  if (!newPassword || newPassword.length < 8) {
    throw new Error(
      "Your new password must contain at least 8 characters."
    );
  }

  const { data, error } = await supabase.auth
    .updateUser({
      password: newPassword
    });

  if (error) {
    throw error;
  }

  return data.user;
}


/* =========================================
   GET CURRENT USER
========================================= */

export async function getCurrentUser() {
  ensureSupabase();

  const { data, error } =
    await supabase.auth.getUser();

  if (error) {
    throw error;
  }

  return data.user;
}


/* =========================================
   GET CURRENT SESSION
========================================= */

export async function getCurrentSession() {
  ensureSupabase();

  const { data, error } =
    await supabase.auth.getSession();

  if (error) {
    throw error;
  }

  return data.session;
}


/* =========================================
   AUTH STATE LISTENER
========================================= */

export function listenToAuthChanges(callback) {
  ensureSupabase();

  if (typeof callback !== "function") {
    throw new Error(
      "An authentication callback is required."
    );
  }

  const {
    data: { subscription }
  } = supabase.auth.onAuthStateChange(
    (event, session) => {
      callback({
        event,
        session,
        user: session?.user || null
      });
    }
  );

  return subscription;
}


/* =========================================
   AUTHENTICATION STATUS
========================================= */

export async function isAuthenticated() {
  const session = await getCurrentSession();

  return Boolean(session?.user);
     }
     
