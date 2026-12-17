import os, sqlite3, json, time, threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

DB = os.getenv("DB", "desk.db")
VERSION = os.getenv("VERSION", "local")
lock = threading.Lock()
counts = [0, 0, 0.]

def connect():
    return sqlite3.connect(DB, timeout=3)

def init():
    with connect() as db:
        db.executescript("""
        PRAGMA journal_mode=WAL;
        CREATE TABLE IF NOT EXISTS cases(id INTEGER PRIMARY KEY, title TEXT, severity TEXT, status TEXT);
        CREATE TABLE IF NOT EXISTS events(id INTEGER PRIMARY KEY, stamp TEXT DEFAULT CURRENT_TIMESTAMP, node TEXT, message TEXT);
        """)

def change(db, data):
    if not isinstance(data, dict):
        raise ValueError
    if "id" in data:
        i, status = data["id"], data.get("status")
        if type(i) != int or not 0 < i < 2**63 or status not in ("Open","Investigating","Resolved"):
            raise ValueError
        if not db.execute("UPDATE cases SET status=? WHERE id=?", (status,i)).rowcount:
            raise KeyError
    else:
        title, severity = data.get("title"), data.get("severity")
        if not isinstance(title,str) or not 1 <= len(title.strip()) <= 120 or severity not in ("Low","Medium","High","Critical"):
            raise ValueError
        status = "Open"
        i = db.execute("INSERT INTO cases(title,severity,status) VALUES(?,?,?)",(title.strip(),severity,status)).lastrowid
    db.execute("INSERT INTO events(node,message) VALUES(?,?)",(os.getenv("HOSTNAME","local"),f"#{i} → {status}"))
    return {"id":i,"status":status}

class Handler(BaseHTTPRequestHandler):
    def send(self, code, body, mime="application/json"):
        raw = (json.dumps(body) if mime=="application/json" else body).encode()
        self.send_response(code)
        self.send_header("X-Watchdesk-Replica", os.getenv("HOSTNAME", "local"))
        self.send_header("Content-Type",mime)
        self.send_header("Content-Length",str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def route(self):
        if self.command=="POST":
            if self.path!="/cases":
                return self.send(404,{})
            n=int(self.headers.get("Content-Length",0))
            if not 0<n<=2048 or self.headers.get_content_type()!="application/json":
                raise ValueError
            data=json.loads(self.rfile.read(n))
            with connect() as db:
                result=change(db,data)
            return self.send(200,result)
        if self.path=="/":
            return self.send(200,Path("index.html").read_text(),"text/html; charset=utf-8")
        if self.path=="/live":
            return self.send(200,{"version":VERSION})
        if self.path=="/metrics":
            with lock:
                a,b,c=counts
            return self.send(200,f"desk_requests_total {a}\ndesk_errors_total {b}\ndesk_seconds_total {c}\n","text/plain; version=0.0.4")
        with connect() as db:
            db.row_factory=sqlite3.Row
            if self.path=="/ready":
                db.execute("SELECT id FROM cases LIMIT 1")
                return self.send(200,{"version":VERSION})
            if self.path in ("/cases","/events"):
                rows=db.execute("SELECT * FROM "+self.path[1:]+" ORDER BY id DESC LIMIT 100")
                return self.send(200,[dict(r) for r in rows])
        self.send(404,{})

    def do_GET(self):
        start=time.monotonic()
        try:
            self.route()
        except (ValueError,RecursionError):
            self.send(400,{"error":"Invalid input"})
        except KeyError:
            self.send(404,{})
        except sqlite3.Error:
            self.send(503,{"error":"Storage unavailable"})
        finally:
            if self.path in ("/cases","/events"):
                with lock:
                    counts[0]+=1
                    counts[1]+=int(getattr(self,"code",500)>=500)
                    counts[2]+=time.monotonic()-start

    do_POST=do_GET
    def log_request(self,code,size="-"):
        self.code=code
        if self.path not in ("/live","/ready","/metrics"):
            print(json.dumps(dict(method=self.command,path=self.path.split("?")[0],code=code)),flush=True)

if __name__=="__main__":
    init()
    ThreadingHTTPServer(("0.0.0.0",8080),Handler).serve_forever()
