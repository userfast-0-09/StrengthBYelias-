"""Check production browser preflights without sending credentials or changing data."""
from concurrent.futures import ThreadPoolExecutor
from urllib.error import HTTPError
from urllib.request import HTTPRedirectHandler, Request, build_opener

SITE = "https://strengthbyelias.netlify.app"
FUNCTIONS = "https://paslqcngygxnrdawrohu.supabase.co/functions/v1/"
NAMES = ("pt-coach-login", "pt-register", "pt-admin-setup")
ORIGINS = (SITE, "https://userfast-0-09.github.io", "https://other-project.netlify.app")


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def check(pair):
    name, origin = pair
    request = Request(FUNCTIONS + name, method="OPTIONS", headers={
        "Origin": origin,
        "Access-Control-Request-Method": "POST",
        "Access-Control-Request-Headers": "apikey,content-type",
    })
    try:
        response = build_opener(NoRedirect).open(request, timeout=20)
    except HTTPError as exc:
        response = exc
    with response:
        headers = response.headers
        allowed = headers.get("Access-Control-Allow-Origin")
        verbs = headers.get("Access-Control-Allow-Methods", "").replace(" ", "").split(",")
        fields = headers.get("Access-Control-Allow-Headers", "").lower().replace(" ", "").split(",")
        if origin == SITE:
            valid = (response.status == 204 and allowed == SITE and "POST" in verbs
                     and {"apikey", "content-type"}.issubset(fields))
        else:
            valid = response.status == 403 and allowed in (None, SITE)
        if not valid:
            raise RuntimeError(f"{name} from {origin}: HTTP {response.status}, allow-origin {allowed!r}")
        return f"{name} from {origin}: HTTP {response.status} OK"


if __name__ == "__main__":
    with ThreadPoolExecutor(max_workers=3) as pool:
        for result in pool.map(check, [(n, o) for n in NAMES for o in ORIGINS]):
            print(result)
