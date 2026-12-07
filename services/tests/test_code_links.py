"""Lien vers la forge d'un commit, déduit de la clé du dépôt (plan 23, lot 1)."""

from app.services.code_links import commit_url

SHA = "0123456789abcdef0123456789abcdef01234567"


def test_known_forges():
    assert commit_url("github.com/acme/site", SHA) == f"https://github.com/acme/site/commit/{SHA}"
    assert commit_url("gitlab.com/acme/team/site", SHA) == f"https://gitlab.com/acme/team/site/-/commit/{SHA}"
    assert commit_url("gitlab.acme.fr/web/site", SHA) == f"https://gitlab.acme.fr/web/site/-/commit/{SHA}"
    assert commit_url("bitbucket.org/acme/site", SHA) == f"https://bitbucket.org/acme/site/commits/{SHA}"


def test_no_link_otherwise():
    assert commit_url("local:site", SHA) is None
    assert commit_url("git.acme.fr/site", SHA) is None, "forge inconnue"
    assert commit_url("github.com", SHA) is None
    assert commit_url(None, SHA) is None
    assert commit_url("github.com/acme/site", None) is None
    assert commit_url("github.com/acme/site", "../../evil") is None
