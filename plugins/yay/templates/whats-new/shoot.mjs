// /yay:whats-new shots, run by `yayh whats-new run` from <e2e>/.yay-release/whats-new/.
//   node shoot.mjs <base url> <rows.tsv> <img dir>   rows: id phase as path crop mark steps note ('-' = empty)
//   node shoot.mjs --sheet <img dir> <out.jpg>        the contact sheet of every jpg in <img dir>
// Prints one FAIL line per failed row (FAIL<TAB><id>-<phase><TAB><detail>), nothing for a pass.
import fs from 'fs';
import path from 'path';
import { chromium } from '@playwright/test';

const ERROR_TEXT = /critical error on this website|Fatal error|Parse error|The theme is missing|Sorry, you are not allowed to access this page/i;
const VIEW = { width: 1280, height: 800 };
const WAIT = 10000;
const PAD = 24;
const PHASES = [ 'before', 'after', 'setting' ];

class Fail extends Error {}
const cell = ( s ) => ( s === undefined || s.trim() === '-' ? '' : s.trim() );
const oneLine = ( s ) => String( s ).split( '\n' )[ 0 ].replace( /\s+/g, ' ' ).trim();

// need: the first element <css> matches, visible within 10s, else a Fail naming <what>.
const need = async ( page, css, what ) => {
	const el = page.locator( css ).first();
	try {
		await el.waitFor( { state: 'visible', timeout: WAIT } );
	} catch ( e ) {
		throw new Fail( `${ what } ${ css } matches nothing in ${ WAIT / 1000 }s` );
	}
	return el;
};

// go: open <p> and fail on an HTTP error.
const go = async ( page, base, p ) => {
	const res = await page.goto( new URL( p, base ).href, { waitUntil: 'domcontentloaded' } );
	if ( res && res.status() >= 400 ) throw new Fail( `HTTP ${ res.status() } at ${ p }` );
};

// step: one of click=<css> fill=<css>:<text> wait=<css> goto=<path> press=<key>.
const step = async ( page, base, s ) => {
	const i = s.indexOf( '=' );
	const op = i < 0 ? s : s.slice( 0, i );
	const arg = i < 0 ? '' : s.slice( i + 1 );
	if ( op === 'click' ) return ( await need( page, arg, 'click' ) ).click();
	if ( op === 'wait' ) return need( page, arg, 'wait' );
	if ( op === 'goto' ) return go( page, base, arg );
	if ( op === 'press' ) return page.keyboard.press( arg );
	if ( op === 'fill' ) {
		const j = arg.indexOf( ':' );
		if ( j < 0 ) throw new Fail( `fill needs <css>:<text>, got ${ arg }` );
		return ( await need( page, arg.slice( 0, j ), 'fill' ) ).fill( arg.slice( j + 1 ) );
	}
	throw new Fail( `unknown step ${ s }` );
};

// docBox: the element's box in page coordinates and the page size.
const docBox = ( el ) =>
	el.evaluate( ( n ) => {
		const r = n.getBoundingClientRect();
		const d = document.documentElement;
		return {
			x: r.left + scrollX, y: r.top + scrollY, width: r.width, height: r.height,
			pageW: Math.max( d.scrollWidth, innerWidth ), pageH: Math.max( d.scrollHeight, innerHeight ),
		};
	} );

// markBox: a 3px red box over the element, appended to body.
const markBox = ( el ) =>
	el.evaluate( ( n ) => {
		const r = n.getBoundingClientRect();
		const b = document.body;
		let ox = 0;
		let oy = 0;
		if ( getComputedStyle( b ).position !== 'static' ) {
			const br = b.getBoundingClientRect();
			ox = br.left + scrollX + b.clientLeft;
			oy = br.top + scrollY + b.clientTop;
		}
		const d = document.createElement( 'div' );
		const css = {
			position: 'absolute', left: `${ r.left + scrollX - ox - 4 }px`, top: `${ r.top + scrollY - oy - 4 }px`,
			width: `${ r.width + 8 }px`, height: `${ r.height + 8 }px`, border: '3px solid #e11d48', 'border-radius': '4px',
			'box-sizing': 'border-box', 'pointer-events': 'none', 'z-index': '2147483647', margin: '0', padding: '0',
		};
		for ( const [ k, v ] of Object.entries( css ) ) d.style.setProperty( k, v, 'important' );
		b.appendChild( d );
	} );

// login: a context per role, logged in at /wp-login.php (guest: none). A failed login is kept as its message.
const login = async ( browser, base, as ) => {
	const ctx = await browser.newContext( { viewport: VIEW } );
	if ( as === 'guest' ) return { ctx };
	const page = await ctx.newPage();
	try {
		await go( page, base, '/wp-login.php' );
		await page.fill( '#user_login', as );
		await page.fill( '#user_pass', 'password' );
		await page.click( '#wp-submit' );
		await page.waitForURL( ( u ) => ! u.pathname.endsWith( '/wp-login.php' ), { timeout: 15000 } );
		return { ctx };
	} catch ( e ) {
		return { ctx, error: `cannot log in as ${ as }: ${ oneLine( e.message ) }` };
	} finally {
		await page.close();
	}
};

const shoot = async ( page, base, row, file ) => {
	await go( page, base, row.path );
	for ( const s of row.steps.split( ';' ).map( ( x ) => x.trim() ).filter( Boolean ) ) await step( page, base, s );
	await page.waitForLoadState( 'networkidle', { timeout: WAIT } ).catch( () => {} );
	if ( new URL( page.url() ).pathname.endsWith( '/wp-login.php' ) && ! row.path.includes( 'wp-login.php' ) ) {
		throw new Fail( `landed on the login page (as ${ row.as })` );
	}
	const text = await page.locator( 'body' ).innerText().catch( () => '' );
	const m = text.match( ERROR_TEXT );
	if ( m ) throw new Fail( `the page shows "${ m[ 0 ] }"` );
	const crop = row.crop ? await need( page, row.crop, 'crop' ) : null;
	const mark = row.mark ? await need( page, row.mark, 'mark' ) : null;
	if ( mark ) {
		if ( ! crop ) await mark.scrollIntoViewIfNeeded();
		await markBox( mark );
	}
	if ( ! crop ) return page.screenshot( { path: file, type: 'jpeg', quality: 80 } );
	const b = await docBox( crop );
	const x = Math.max( 0, Math.floor( b.x - PAD ) );
	const y = Math.max( 0, Math.floor( b.y - PAD ) );
	const clip = {
		x, y,
		width: Math.max( 1, Math.min( b.pageW, Math.ceil( b.x + b.width + PAD ) ) - x ),
		height: Math.max( 1, Math.min( b.pageH, Math.ceil( b.y + b.height + PAD ) ) - y ),
	};
	return page.screenshot( { path: file, type: 'jpeg', quality: 80, fullPage: true, clip } );
};

const shots = async ( base, rowsFile, img ) => {
	const rows = fs.readFileSync( rowsFile, 'utf8' ).split( '\n' ).filter( ( l ) => l.trim() && ! l.startsWith( 'id\tphase\t' ) )
		.map( ( l ) => {
			const [ id, phase, as, p, crop, mark, steps ] = l.split( '\t' ).map( cell );
			return { id, phase, as, path: p || '/', crop, mark, steps };
		} );
	fs.mkdirSync( img, { recursive: true } );
	const browser = await chromium.launch();
	const roles = {};
	let failed = 0;
	for ( const row of rows ) {
		const file = path.join( img, `${ row.id }-${ row.phase }.jpg` );
		fs.rmSync( file, { force: true } );
		roles[ row.as ] ??= await login( browser, base, row.as );
		const page = await roles[ row.as ].ctx.newPage();
		try {
			if ( roles[ row.as ].error ) throw new Fail( roles[ row.as ].error );
			await shoot( page, base, row, file );
		} catch ( e ) {
			failed++;
			fs.rmSync( file, { force: true } );
			process.stdout.write( `FAIL\t${ row.id }-${ row.phase }\t${ oneLine( e.message ) }\n` );
		} finally {
			await page.close();
		}
	}
	await browser.close();
	return failed ? 1 : 0;
};

const esc = ( s ) => s.replace( /[&<>"]/g, ( c ) => ( { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[ c ] ) );

const sheet = async ( img, out ) => {
	const groups = new Map();
	for ( const f of fs.readdirSync( img ).filter( ( n ) => /\.jpe?g$/i.test( n ) ).sort() ) {
		const name = f.replace( /\.jpe?g$/i, '' );
		const k = name.lastIndexOf( '-' );
		const id = k > 0 ? name.slice( 0, k ) : name;
		const phase = k > 0 ? name.slice( k + 1 ) : '';
		if ( ! groups.has( id ) ) groups.set( id, [] );
		groups.get( id ).push( { f, phase } );
	}
	if ( ! groups.size ) {
		process.stdout.write( `WARN\tsheet\tno shots in ${ img }\n` );
		return 0;
	}
	const rank = ( p ) => ( PHASES.includes( p ) ? PHASES.indexOf( p ) : PHASES.length );
	const rows = [ ...groups ].map( ( [ id, list ] ) =>
		'<div class="row">' + list.sort( ( a, b ) => rank( a.phase ) - rank( b.phase ) ).map( ( { f, phase } ) =>
			`<figure><img src="data:image/jpeg;base64,${ fs.readFileSync( path.join( img, f ) ).toString( 'base64' ) }"><figcaption>${ esc( `${ id } ${ phase }` ) }</figcaption></figure>`
		).join( '' ) + '</div>' ).join( '' );
	const html = `<!DOCTYPE html><html><head><meta charset="utf-8"><style>
body{margin:16px;font:13px/1.3 system-ui,sans-serif;background:#fff;color:#111}
.row{display:flex;gap:16px;align-items:flex-start;padding:12px 0;border-bottom:1px solid #ddd}
figure{margin:0;width:320px}img{width:320px;display:block;border:1px solid #ccc}
figcaption{padding-top:4px;font-weight:600}
</style></head><body>${ rows }</body></html>`;
	const browser = await chromium.launch();
	const page = await browser.newPage( { viewport: { width: 1060, height: 600 } } );
	await page.setContent( html, { waitUntil: 'load' } );
	await page.screenshot( { path: out, type: 'jpeg', quality: 70, fullPage: true } );
	await browser.close();
	return 0;
};

const [ a, b, c ] = process.argv.slice( 2 );
process.exitCode = a === '--sheet' ? await sheet( b, c ) : await shots( a, b, c );
