#!/bin/bash
if [ -d "/data/cache/cache" ]; then
	echo "Running fast permissions check - listing files that fail permission check:"
	if ! su -s /bin/sh "${WEBUSER}" -c '
		inaccessible=$(find /data/cache/cache -maxdepth 1 \( ! -readable -o ! -writable \) -print -quit) || exit 1
		if [ -n "$inaccessible" ]; then
			printf "%s\n" "$inaccessible"
			exit 1
		fi
	' || [[ "$FORCE_PERMS_CHECK" == "true" ]]; then
		echo "Doing full checking of permissions (This WILL take a long time on large caches)..."
		find /data \! -user ${WEBUSER} -exec chown ${WEBUSER}:${WEBUSER} '{}' +
		echo "Permissions ok"
	else
		echo "Fast permissions check successful, if you have any permissions error try running with -e FORCE_PERMS_CHECK = true"
	fi
fi
