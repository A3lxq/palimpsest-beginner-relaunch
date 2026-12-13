#!/usr/bin/env python3
"""Palimpsest Retail -- Build Two: The Relaunch. Flask app, flags
substituted in from the environment at startup via
flags/generate_flags.py (copied in alongside this file by the
Dockerfile). Backed by a small SQLite database seeded at startup."""
import os
import sqlite3
import sys
from pathlib import Path

from flask import Flask, Response, abort, render_template, request

sys.path.insert(0, "/opt")
from generate_flags import flag_for  # noqa: E402

CTF_SECRET = os.environ.get("CTF_SECRET")
if not CTF_SECRET:
    print("CTF_SECRET must be set", file=sys.stderr)
    sys.exit(1)


def flag(n: int) -> str:
    return flag_for(n, CTF_SECRET)


PUBLIC_ROOT = Path("/srv/public").resolve()
INVOICE_ROOT = Path("/app/invoices").resolve()
DB_PATH = "/app/data/palimpsest.db"

OPS_PASSWORD = "RelaunchOps2019!"  # ops_lead's own DB password -- distinct from deploy's SSH password
DEPLOY_PASSWORD = os.environ.get("DEPLOY_PASSWORD", "changeme")

app = Flask(__name__)


def init_db():
    Path("/app/data").mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(DB_PATH)
    conn.executescript(
        """
        DROP TABLE IF EXISTS users;
        DROP TABLE IF EXISTS products;
        DROP TABLE IF EXISTS reviews;
        CREATE TABLE users (id INTEGER PRIMARY KEY, username TEXT, password TEXT, notes TEXT);
        CREATE TABLE products (id INTEGER PRIMARY KEY, name TEXT, price TEXT);
        CREATE TABLE reviews (id INTEGER PRIMARY KEY, product_id INTEGER, author TEXT, body TEXT);
        """
    )
    conn.execute(
        "INSERT INTO users VALUES (?, ?, ?, ?)",
        (1, "demo", "demo123", "Just a normal customer account."),
    )
    conn.execute(
        "INSERT INTO users VALUES (?, ?, ?, ?)",
        (2, "ops_lead", OPS_PASSWORD,
         f"ops_lead's own login -- unrelated to the deploy account's own credentials. Flag: {flag(4)}"),
    )
    conn.execute("INSERT INTO products VALUES (1, 'Driftwood Desk Lamp v2', '26.00')")
    conn.execute("INSERT INTO products VALUES (2, 'Palimpsest Tote Bag v2', '13.00')")
    conn.execute(
        "INSERT INTO reviews VALUES (101, 1, 'A. Rourke', 'Still works great, no complaints.')"
    )
    conn.execute(
        "INSERT INTO reviews VALUES (?, 2, 'qa-internal', ?)",
        (102, f"Internal QA placeholder, not a real customer review -- never cleaned up before launch. Flag: {flag(2)}"),
    )
    conn.commit()
    conn.close()


init_db()


def db():
    return sqlite3.connect(DB_PATH)


@app.route("/")
def index():
    conn = db()
    products = conn.execute("SELECT id, name, price FROM products").fetchall()
    conn.close()
    return render_template("index.html", products=products)


@app.route("/changelog")
def changelog():
    return render_template("changelog.html")


@app.route("/login", methods=["GET", "POST"])
def login():
    error = None
    user = None
    if request.method == "POST":
        username = request.form.get("username", "")
        password = request.form.get("password", "")
        conn = db()
        # Deliberately unparameterized -- Build Two's login was rewritten
        # from scratch during the relaunch and nobody carried over the
        # parameterized-query convention Build One's ORM had used.
        query = f"SELECT id, username, notes FROM users WHERE username = '{username}' AND password = '{password}'"
        try:
            row = conn.execute(query).fetchone()
        except sqlite3.Error as exc:
            conn.close()
            return render_template("login.html", error=f"Database error: {exc}"), 400
        conn.close()
        if row:
            user = {"id": row[0], "username": row[1], "notes": row[2]}
        else:
            error = "Invalid username or password."
    return render_template("login.html", error=error, user=user, login_flag=flag(3) if user else None)


@app.route("/search")
def search():
    q = request.args.get("q", "")
    conn = db()
    # Same story as /login -- string-built, no parameterization.
    query = f"SELECT id, name, price FROM products WHERE name LIKE '%{q}%'"
    try:
        rows = conn.execute(query).fetchall()
    except sqlite3.Error as exc:
        conn.close()
        return render_template("search.html", q=q, rows=[], error=str(exc)), 400
    conn.close()
    return render_template("search.html", q=q, rows=rows, error=None)


@app.route("/api/reviews/<int:review_id>")
def review_detail(review_id):
    conn = db()
    row = conn.execute(
        "SELECT id, product_id, author, body FROM reviews WHERE id = ?", (review_id,)
    ).fetchone()
    conn.close()
    if row is None:
        abort(404)
    # No check that this review is actually meant to be reachable by a
    # given visitor -- any id in range returns its full body, same bug
    # class Build One shipped on /api/orders/<id>, never actually fixed.
    return {"id": row[0], "product_id": row[1], "author": row[2], "body": row[3]}


@app.route("/invoice")
def invoice():
    filename = request.args.get("file", "")
    if not filename:
        return render_template("invoice.html", files=["INV-2001.txt", "INV-2002.txt"])
    # Intended to only ever serve files inside INVOICE_ROOT -- no
    # sanitization of '..' segments at all, so this resolves wherever
    # the caller points it.
    target = (INVOICE_ROOT / filename).resolve()
    if not target.is_file():
        abort(404)
    return target.read_bytes(), 200, {"Content-Type": "text/plain"}


@app.route("/robots.txt")
def robots():
    return Response("User-agent: *\nDisallow: /legacy-admin/\n", mimetype="text/plain")


@app.route("/<path:filepath>")
def public_static(filepath):
    target = (PUBLIC_ROOT / filepath).resolve()
    if PUBLIC_ROOT not in target.parents and target != PUBLIC_ROOT:
        abort(403)
    if not target.is_file():
        abort(404)
    return target.read_bytes(), 200, {"Content-Type": "application/octet-stream"}


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
