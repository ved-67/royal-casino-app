# Royal Casino App

A mobile-first social casino demo for entertainment and software-learning purposes. All gameplay uses free virtual credits only. Credits have no real-world cash value and cannot be purchased, transferred, withdrawn or redeemed. No real-money wagers, payment collection or cash prizes are supported.

## Stack
- Vite + vanilla JavaScript
- Supabase Auth + PostgreSQL + Row Level Security
- Vercel static hosting

## 1. Requirements
- Node.js 20 or newer
- npm
- Git
- A Supabase project

## 2. Clone and install
```bash
git clone https://github.com/ved-67/royal-casino-app.git
cd royal-casino-app
npm install
```

## 3. Configure Supabase
1. Create a project at https://supabase.com/dashboard.
2. Open **SQL Editor** in the project dashboard.
3. Paste the complete contents of `supabase/schema.sql` and run it.
4. Open **Project Settings → API** (or the API keys page).
5. Copy the Project URL and the publishable key (or legacy anon key). Never use a service-role/secret key in a browser app.

Create a local environment file:
```bash
cp .env.example .env.local
```
Set these values in `.env.local`:
```env
VITE_SUPABASE_URL=https://YOUR_PROJECT.supabase.co
VITE_SUPABASE_ANON_KEY=YOUR_PUBLIC_ANON_OR_PUBLISHABLE_KEY
```

## 4. Run locally
```bash
npm run dev
```
Open the local URL printed by Vite (usually http://localhost:5173).

## 5. Create an admin
Register your own account through the app. In Supabase Dashboard → Authentication → Users, find that user UUID. In SQL Editor run:
```sql
update public.profiles
set is_admin = true
where id = 'YOUR_AUTH_USER_UUID';
```
Only do this for accounts you control. The browser cannot promote itself to admin.

## 6. Build and preview
```bash
npm run build
npm run preview
```
Vite writes production files to `dist/`.

## 7. Deploy to Vercel
1. Push this repository to GitHub.
2. In https://vercel.com/new, import `ved-67/royal-casino-app`.
3. Framework preset: **Vite**. Build command: `npm run build`. Output directory: `dist`.
4. Add environment variables `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` in Vercel Project Settings → Environment Variables.
5. Deploy. Redeploy after changing environment variables.
6. In Supabase Authentication → URL Configuration, add your Vercel deployment URL to Site URL and Redirect URLs.

## Environment variables
| Name | Required | Description |
|---|---|---|
| `VITE_SUPABASE_URL` | Yes | Supabase project URL |
| `VITE_SUPABASE_ANON_KEY` | Yes | Public anon/publishable key only |

## Database notes
The SQL script creates profiles, virtual wallets, game history, a virtual-credit ledger and admin logs. It enables RLS and uses a database function to process game rounds atomically. The signup trigger grants 500 free credits. Game outcomes are generated server-side and recorded in the database.

## Important
This is a virtual-credit entertainment prototype. Do not add payment collection, cash redemption, transfers or real-money wagering to this codebase. Review Supabase Auth email-confirmation settings before inviting testers.
