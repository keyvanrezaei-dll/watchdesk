import unittest,app,sqlite3
class TestDesk(unittest.TestCase):
    def setUp(self):
        self.db=sqlite3.connect(':memory:')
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
