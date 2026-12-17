import unittest,app,sqlite3
class TestDesk(unittest.TestCase):
    def setUp(self):
        self.db=sqlite3.connect(':memory:')
        self.addCleanup(self.db.close)
        self.db.executescript('CREATE TABLE cases(id INTEGER PRIMARY KEY,title,severity,status); CREATE TABLE events(node,message);')
    def test_bad(self):
        for d in [None,{},dict(title='x',severity='urgent'),dict(id=1,status='bad')]:
            with self.assertRaises(ValueError):
                app.change(self.db,d)
    def test_missing(self):
        with self.assertRaises(KeyError):
            app.change(self.db,dict(id=2,status='Open'))
    def test_create(self):
        self.assertEqual(app.change(self.db,dict(title='Test',severity='High')),dict(id=1,status='Open'))


class WorkspaceTest(unittest.TestCase):
    """Exercise real HTTP parsing and SQLite without a listening socket."""
    def setUp(self):
        import tempfile
        from unittest.mock import patch
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.password = app.secrets.token_hex(16)
        settings = patch.multiple(app, DB=folder.name + '/test.db', PASSWORD=self.password)
        settings.start()
        self.addCleanup(settings.stop)
        app.init()

    def call(self, path, data=None, cookie=''):
        from io import BytesIO
        from unittest.mock import Mock
        from http.client import HTTPResponse
        stream = Mock()
        method = 'GET' if data is None else 'POST'
        body = app.json.dumps(data).encode() if data is not None else b''
        request = (f'{method} /{path} HTTP/1.0\r\nCookie: {cookie}\r\n'
                   f'Content-Type: application/json\r\nContent-Length: {len(body)}\r\n\r\n')
        result = BytesIO()
        stream.makefile.return_value = BytesIO(request.encode()+body)
        stream.sendall.side_effect = result.write
        app.Handler(stream, ('localhost', 0), None)
        stream.makefile.return_value = BytesIO(result.getvalue())
        response = HTTPResponse(stream)
        response.begin()
        return response

    def test_workspace(self):
        self.assertEqual(self.call('cases').status, 401)
        self.assertEqual(self.call('events').status, 401)
        self.assertEqual(self.call('login', {'password':'wrong'}).status, 401)
        login = self.call('login', {'password':self.password})
        cookie = login.getheader('Set-Cookie').split(';')[0]
        self.assertEqual(self.call('cases',dict(title='Alert',severity='Critical'),cookie).status,200)
        self.assertEqual(self.call('cases',dict(id=1,status='Investigating'),cookie).status,200)
        self.assertIn(b'Investigating',self.call('events',cookie=cookie).read())
        self.assertEqual(self.call('logout',{},cookie).status,200)
        self.assertEqual(self.call('cases',cookie=cookie).status,401)
        app.PASSWORD = None
        self.assertEqual(self.call('cases').status,200)
        self.assertEqual(self.call('ready').status,200)
        for image in ['favicon.png', 'banner.png']:
            self.assertTrue(self.call(image).read().startswith(b'\x89PNG'))
