-- Removes the Finance sidebar section added on 2026-12-10 (data change, no schema).
DELETE FROM public.sec_navigation_items WHERE key = 'nav_finance_application_payments';
DELETE FROM public.sec_navigation_items WHERE key = 'grp_nav_finance';
