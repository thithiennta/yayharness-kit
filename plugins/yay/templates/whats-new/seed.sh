# shellcheck shell=bash
# The /yay:whats-new site's sample store. Sourced by lib/whatsnew.sh with wp() pointed at
# the release site, after every start, so each step must be safe to repeat. A failed step is
# logged and the rest still run.
set +e

wp rewrite structure '/%postname%/' --hard
if wp plugin is-active woocommerce; then
	wp user get customer >/dev/null 2>&1 || wp user create customer customer@example.com \
		--role=customer --user_pass=password --first_name=Jane --last_name=Smith
	wp option update woocommerce_coming_soon no
	wp option update woocommerce_onboarding_profile '{"skipped":true}' --format=json
	wp option update woocommerce_default_country 'US:CA'
	wp option update woocommerce_currency 'USD'
	wp wc tool run install_pages --user=admin >/dev/null
	wp wc payment_gateway update cod --enabled=true --user=admin >/dev/null
	if [ "$(wp post list --post_type=product --format=count)" -lt 5 ]; then
		# The sample products and their images come from the web, which e2e configs often block.
		blk="$(wp config get WP_HTTP_BLOCK_EXTERNAL 2>/dev/null)"
		[ -z "$blk" ] || wp config set WP_HTTP_BLOCK_EXTERNAL false --raw
		wp plugin install wordpress-importer --activate || wp plugin activate wordpress-importer
		wp import wp-content/plugins/woocommerce/sample-data/sample_products.xml --authors=skip
		if [ "$blk" = 1 ] || [ "$blk" = true ]; then wp config set WP_HTTP_BLOCK_EXTERNAL true --raw
		elif [ -n "$blk" ]; then wp config set WP_HTTP_BLOCK_EXTERNAL false --raw; fi
	fi
	cid="$(wp user get customer --field=ID)"
	if [ "$(wp wc shop_order list --customer="$cid" --user=admin --format=count)" = "0" ]; then
		pid="$(wp wc product list --type=simple --per_page=1 --field=id --user=admin)"
		wp wc shop_order create --customer_id="$cid" --status=completed --user=admin \
			--line_items="[{\"product_id\":$pid,\"quantity\":1}]" >/dev/null
	fi
else
	wp user get customer >/dev/null 2>&1 || wp user create customer customer@example.com \
		--role=subscriber --user_pass=password
fi
