from lib import sql
H=lambda: sql("select md5(coalesce((select string_agg(p::text,chr(0+44) order by id) from staff_portfolios p),chr(44))||coalesce((select string_agg(s::text,chr(44) order by id) from staff_portfolio_scopes s),chr(44))||(select string_agg(u::text,chr(44) order by id) from sec_user_roles u))")
