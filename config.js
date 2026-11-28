
const SUPABASE_URL = "https://fnthcrebohtgkiirzrwe.supabase.co";
const SUPABASE_PUBLISHABLE_KEY = "sb_publishable_geKGqpolLt0JKXga-Tr36w_yT-6H70S";

const db = window.supabase.createClient(
  SUPABASE_URL,
  SUPABASE_PUBLISHABLE_KEY
);
