from django.test import TestCase


class PageTests(TestCase):
    def test_home(self):
        self.assertContains(self.client.get("/"), "AI-Deployment")

    def test_healthz(self):
        self.assertEqual(self.client.get("/healthz").json(), {"status": "ok"})

    def test_admin_requires_login(self):
        self.assertRedirects(self.client.get("/admin/"), "/admin/login/?next=/admin/")
