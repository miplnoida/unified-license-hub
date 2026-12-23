import asyncio, os, sys
from playwright.async_api import async_playwright, expect
BASE='http://localhost:8080'
PW='DraftDemo!2026'
async def start(p):
    b=await p.chromium.launch(headless=True)
    c=await b.new_context(viewport={'width':1280,'height':1800})
    pg=await c.new_page()
    pg.on('console', lambda m: print('CONSOLE',m.type,m.text[:300]) if m.type=='error' else None)
    return b,c,pg
async def login(pg,email,pw=PW):
    await pg.goto(BASE+'/login')
    await pg.locator('#login-email').fill(email)
    await pg.locator('#login-password').fill(pw)
    await pg.locator('#login-password').press('Enter')
async def snap(pg,n=6000):
    print((await pg.locator('body').aria_snapshot())[:n])
