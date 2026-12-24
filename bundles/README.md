# Offline bundles

The binary packages are intentionally not committed to Git (Elasticsearch
7.16.3 `.deb` is about 297 MB).  They are published as GitHub Release assets.

## Elasticsearch 7.16.3

```bash
sudo bash scripts/fetch-elasticsearch.sh
```

The script downloads and verifies:

```
bundles/elasticsearch-7.16.3-amd64.deb
SHA-256: 03992d97930b734155981076b3cd250c22742f3876f5f135f374940d1cb3ae2e
```

Release asset:
`https://github.com/RoBiN19666/onlyoffice-workspace/releases/download/elasticsearch-7.16.3/elasticsearch-7.16.3-amd64.deb`

The base installer (`install-Debian/install-preq.sh`) uses this local file when
it is present and skips adding the `artifacts.elastic.co` APT repository.  The
file is the unmodified official Debian package for Elasticsearch 7.16.3.

The release asset is published by the manual GitHub Actions workflow
`.github/workflows/publish-elasticsearch.yml`.  It downloads the official
package (falling back to public Elastic mirrors), verifies the SHA-256, and
uploads it to the `elasticsearch-7.16.3` release.

If a copy was downloaded separately through a VPN, place it at the path above
and run the fetch script again; the script will verify it and reuse it.
