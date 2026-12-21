# Rasters are copied in as published, and checked against recorded digests
# when fetched. The one exception is the fill layer, a cut of the 2016 edition
# committed under data/moi2016/. See README.md.
FROM outdoorsafetylab/demd:2.0.0

COPY dem/2026/ /var/lib/dem/
COPY data/moi2016/ /var/lib/dem-moi2016/

# Layers are tried in order: the fill only answers where the current edition
# has no value.
CMD ["sh", "-c", "exec /usr/sbin/demd -p $PORT -A \"$AUTH\" /var/lib/dem/ /var/lib/dem-moi2016/"]
