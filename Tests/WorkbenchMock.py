"""Loopback only. No production accounts or project data."""
from base64 import b64decode
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
from urllib.parse import urlsplit, parse_qsl

flows = json.loads(Path(__file__).with_name('flows.json').read_text(encoding='utf8'))
accounts = ['enterprise', 'fde', 'preview']
root = '/api/workspace/v2/'
png = b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=')


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, data, status=200, cookie=None):
        image = isinstance(data, bytes)
        raw = data if image else json.dumps(data).encode()
        self.send_response(status)
        if cookie:
            self.send_header('Set-Cookie', cookie + '; Path=/; HttpOnly')
        self.send_header('Content-Type', 'image/png' if image else 'application/json')
        self.send_header('Content-Length', str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    @staticmethod
    def user(uid):
        return dict(id=uid, name=['需求方', '交付顾问', '运营同事'][uid-1],
                    role='operator' if uid == 3 else 'member')

    def do_POST(self):
        if self.headers.get('Origin') != 'http://127.0.0.1:18764':
            return self.reply({}, 403)
        if self.path == '/api/users/logout':
            return self.reply({}, cookie='demo=; Max-Age=0')
        if self.path != '/api/portal/login':
            return self.reply({}, 405)
        p = json.loads(self.rfile.read(int(self.headers['Content-Length'])))
        for uid, name in enumerate(accounts, 1):
            if p == dict(email=name+'@example.invalid', password='fixture'):
                return self.reply(dict(user=self.user(uid)), cookie='demo='+str(uid))
        return self.reply({}, 401)

    def do_GET(self):
        url = urlsplit(self.path)
        q = dict(parse_qsl(url.query))
        path = url.path
        if path == '/ready':
            return self.reply({})
        uid = int({'demo=1': 1, 'demo=2': 2, 'demo=3': 3}.get(self.headers.get('Cookie'), 0))
        if not uid:
            return self.reply({}, 401)
        staff = uid == 3
        if path == '/api/portal/me':
            return self.reply(dict(user=self.user(uid)))
        if path == root+'context':
            return self.reply(dict(user=self.user(uid), canManage=staff, hasFdeProfile=uid == 2,
                                   canManageAccounts=False, teamViews=['overview', 'projects', 'inbox'] if staff else [],
                                   personalViews=['projects', 'submissions']))
        if q.get('manage') == '1' and not staff:
            return self.reply({}, 403)
        title = '订单处理流程优化试点'
        record = dict(kind='projects', id=7, title=title, status='active', stateLabel='进行中',
                      summary='第二期试点结果待复核', number='DEMO-007')
        if path == root+'overview':
            todo = dict(key='task1', title=title, kind='projects', id=7, actionLabel='审核成果',
                        phase='第二期', nodeKey='7:1:p2.fde.work', dueAt='2027-06-25')
            return self.reply(dict(todo=dict(docs=[todo] if staff else [], page=1, totalPages=1,
                                             totalDocs=int(staff)), errors=[]))
        if path == root+'list':
            page = int(q['page'])
            docs = [record]
            if q['view'] == 'messages':
                docs = [dict(record, kind='projects', id=42, status='unread', stateLabel='未读', title='试点记录已提交')]
                if q.get('status') != 'unread':
                    docs.append(dict(record, kind='projects', id=43, status='read', stateLabel='已读'))
            elif q['view'] in ('demands', 'submissions'):
                docs = [dict(record, kind='demands', title='缩短订单核对时间')]
            elif q.get('role') == 'fde' and q.get('status') == 'pending_start':
                docs = []
            elif q.get('q') == '分页':
                docs = [dict(record, id=i) for i in range(1, 22)]
            return self.reply(dict(docs=docs[(page-1)*20:page*20], page=page,
                                   totalPages=max(1, (len(docs)+19)//20), totalDocs=len(docs)))
        if path == '/api/workspace/messages/42/target':
            return self.reply(dict(target=dict(view='projects', id=7, manage=staff)))
        if path == '/api/workspace/messages/43/target':
            return self.reply(dict(target=None))
        if path == root+'detail' and q.get('kind') == 'projects' and q.get('id') == '7':
            return self.reply(dict(record=record, flow=flows[uid-1], allowedActions=[], history=[]))
        if path == root+'file':
            if uid != 1 and q == dict(node='9', file='91', round='1'):
                return self.reply(png)
            return self.reply({}, 403)
        return self.reply({}, 404)


if __name__ == '__main__':
    ThreadingHTTPServer(('127.0.0.1', 18764), Handler).serve_forever()
