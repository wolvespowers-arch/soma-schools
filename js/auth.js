
import { supabase, isSupabaseReady } from "./supabase.js";

function checkConnection() {
  if (!isSupabaseReady()) {
    throw new Error(
      "Soma Schools is not connected to Supabase. Check js/config.js."
    );
  }
}

export async function registerUser({
  fullName,
  email,
  password
}) {
  checkConnection();

  if (!fullName?.trim() || !email?.trim() || !password) {
    throw new Error("Please complete all registration fields.");
  }

  if (password.length < 8) {
    throw new Error("Your password must contain at least 8 characters.");
  }

  const { data, error } = await supabase.auth.signUp({
    email: email.trim(),
    password,
    options: {
      data: {
        display_name: fullName.trim()
      }
    }
  });

  if (error) throw error;

  return data;
}

export async function loginUser({ email, password }) {
  checkConnection();

  if (!email?.trim() || !password) {
    throw new Error("Enter your email and password.");
  }

  const { data, error } = await supabase.auth.signInWithPassword({
    email: email.trim(),
    password
  });

  if (error) throw error;

  return data;
}

export async function logoutUser() {
  checkConnection();

  const { error } = await supabase.auth.signOut();

  if (error) throw error;

  return true;
}

export async function sendPasswordReset(email) {
  checkConnection();

  if (!email?.trim()) {
    throw new Error("Enter your email address.");
  }

  const { error } = await supabase.auth.resetPasswordForEmail(
    email.trim(),
    {
      redirectTo: window.location.origin
    }
  );

  if (error) throw error;

  return true;
}

export async function getCurrentUser() {
  checkConnection();

  const { data, error } = await supabase.auth.getUser();

  if (error) throw error;

  return data.user;
}

export function listenToAuthChanges(callback) {
  checkConnection();

  const {
    data: { subscription }
  } = supabase.auth.onAuthStateChange((event, session) => {
    callback(event, session);
  });

  return () => subscription.unsubscribe();
        }
