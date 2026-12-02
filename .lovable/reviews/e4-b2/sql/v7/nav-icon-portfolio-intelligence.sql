-- Navigation icon (NOT APPLIED - for owner approval). The menu item "Portfolio & Thematic Intelligence" was
-- seeded in September with an icon name that is not in the approved catalogue, so the sidebar shows the
-- fallback icon and the CI check fails. Sets it to the approved "Network" icon. One row.
UPDATE public.sec_navigation_items SET icon_key = 'Network' WHERE key = 'nav_sup_portfolio_intelligence' AND icon_key = 'ChartNetwork';
