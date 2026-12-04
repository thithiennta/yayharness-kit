// /yay:whats-new page: `node render.mjs check|render <dir>` reads <dir>/page.md.
// check prints FAIL lines (or one PASS) and exits 1 on a FAIL; render checks, then writes
// <dir>/index.html from page.html next to this file and prints its path.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const [ mode, dir ] = process.argv.slice( 2 );
if ( ! [ 'check', 'render' ].includes( mode ) || ! dir ) {
	console.error( 'usage: render.mjs check|render <dir>' );
	process.exit( 2 );
}
const src = path.join( dir, 'page.md' );
if ( ! fs.existsSync( src ) ) {
	console.error( `no page.md in ${ dir }` );
	process.exit( 2 );
}

const LABELS = {
	en: {
		legend: '<b class="tier">Free &amp; Pro</b> both versions <b class="tier pro">Pro</b> Pro only',
		zoom: 'Click a screenshot to enlarge it.',
		where: 'Where to turn it on',
		fixed: 'Fixed',
		how: 'How it happened',
		before: 'Before',
		after: 'After',
		footer: ( t ) => `Screenshots are from a test store with sample data, on the ${ t } theme.`,
	},
	vi: {
		legend: '<b class="tier">Free &amp; Pro</b> có ở cả hai bản <b class="tier pro">Pro</b> chỉ bản Pro',
		zoom: 'Bấm vào ảnh để xem lớn.',
		where: 'Bật ở đâu',
		fixed: 'Đã sửa',
		how: 'Cách gặp lỗi',
		before: 'Trước',
		after: 'Sau',
		footer: ( t ) => `Ảnh chụp từ cửa hàng thử nghiệm với dữ liệu mẫu, trên theme ${ t }.`,
	},
};

// ---------- parse ----------
const lines = fs.readFileSync( src, 'utf8' ).split( '\n' );
const fm = {};
let i = 0;
if ( lines[ 0 ] === '---' ) {
	for ( i = 1; i < lines.length && lines[ i ] !== '---'; i++ ) {
		const m = lines[ i ].match( /^([a-z]+):\s*(.*)$/ );
		if ( m ) fm[ m[ 1 ] ] = { value: m[ 2 ].trim(), line: i + 1 };
	}
	i++;
}
const features = [], fixes = [], also = [];
let cur = null, section = 'features';
const head = ( s ) => {
	const m = s.match( /^(.*?)\s*(?:\{#([\w-]+)\})?\s*(?:\[(Pro|Free & Pro)\])?\s*$/ );
	return { title: m[ 1 ].trim(), anchor: m[ 2 ] || '', tier: m[ 3 ] || '' };
};
for ( ; i < lines.length; i++ ) {
	const l = lines[ i ], n = i + 1;
	let m;
	if ( ( m = l.match( /^## (.*)$/ ) ) ) {
		const h = m[ 1 ].trim();
		if ( /^(fixed|đã sửa)$/i.test( h ) ) { section = 'fixes'; cur = null; continue; }
		if ( /^also in\b/i.test( h ) ) { section = 'also'; cur = { title: h, line: n }; continue; }
		section = 'features';
		cur = { ...head( h ), line: n, text: [], keys: {} };
		features.push( cur );
	} else if ( section === 'fixes' && ( m = l.match( /^### (.*)$/ ) ) ) {
		cur = { ...head( m[ 1 ] ), line: n, keys: {} };
		fixes.push( cur );
	} else if ( section === 'also' && ( m = l.match( /^\s*[-*]\s+(.*)$/ ) ) ) {
		also.push( { text: m[ 1 ], line: n } );
	} else if ( cur && section !== 'also' && ( m = l.match( /^(result|setting|bug|how|before|after|before-text|after-text):\s*(.*)$/ ) ) ) {
		cur.keys[ m[ 1 ] ] = { value: m[ 2 ].trim(), line: n };
	} else if ( cur && section === 'features' && l.trim() ) {
		cur.text.push( l.trim() );
	}
}
const alsoTitle = lines.find( ( l ) => /^## also in\b/i.test( l ) );

// ---------- check ----------
const fails = [];
const fail = ( line, msg ) => fails.push( `FAIL\tline ${ line }\t${ msg }` );
const shot = ( k, what, parts ) => { // "img/x.jpg | alt" or, for setting, "path | img/x.jpg | alt"
	const p = k.value.split( '|' ).map( ( s ) => s.trim() );
	if ( p.length !== parts ) return fail( k.line, `${ what }: expected ${ parts } parts separated by |` );
	const [ img, alt ] = p.slice( -2 );
	if ( parts === 3 && ! p[ 0 ] ) fail( k.line, `${ what }: no settings path` );
	if ( ! img ) fail( k.line, `${ what }: no image` );
	else if ( ! fs.existsSync( path.join( dir, img ) ) ) fail( k.line, `${ what }: ${ img } is missing` );
	if ( ! alt ) fail( k.line, `${ what }: empty alt text` );
};
lines.forEach( ( l, k ) => { if ( /\bTODO\b/.test( l ) ) fail( k + 1, 'TODO left' ); } );
for ( const key of [ 'title', 'version', 'lang' ] ) if ( ! fm[ key ]?.value ) fail( 1, `front-matter has no ${ key }` );
if ( fm.lang && ! LABELS[ fm.lang.value ] ) console.log( `WARN\tline ${ fm.lang.line }\tno labels for lang ${ fm.lang.value }, using en` );
for ( const f of features ) {
	if ( ! f.keys.result ) fail( f.line, `${ f.title }: no result shot` );
	else shot( f.keys.result, `${ f.title }: result`, 2 );
	if ( f.keys.setting ) shot( f.keys.setting, `${ f.title }: setting`, 3 );
}
for ( const f of fixes ) {
	if ( ! f.keys.bug?.value ) fail( f.line, `${ f.title }: no bug sentence` );
	for ( const side of [ 'before', 'after' ] ) {
		if ( f.keys[ side ] ) shot( f.keys[ side ], `${ f.title }: ${ side }`, 2 );
		else if ( ! f.keys[ `${ side }-text` ]?.value ) fail( f.line, `${ f.title }: no ${ side } shot or ${ side }-text` );
	}
}
if ( mode === 'check' || fails.length ) {
	console.log( fails.length ? fails.join( '\n' ) : `PASS\tpage\t${ features.length } features, ${ fixes.length } fixes` );
	process.exit( fails.length ? 1 : 0 );
}

// ---------- render ----------
const L = LABELS[ fm.lang.value ] || LABELS.en;
const esc = ( s ) => String( s ).replace( /&/g, '&amp;' ).replace( /</g, '&lt;' ).replace( />/g, '&gt;' ).replace( /"/g, '&quot;' );
const inl = ( s ) => esc( s ).replace( /\*\*(.+?)\*\*/g, '<strong>$1</strong>' ).replace( /`(.+?)`/g, '<code>$1</code>' );
const parts = ( v ) => v.split( '|' ).map( ( s ) => s.trim() );
const img = ( v, cls = '' ) => { const [ f, alt ] = parts( v ); return `<img class="zoom ${ cls }" src="${ esc( f ) }" alt="${ esc( alt ) }" loading="lazy">`; };
const tier = ( t ) => t ? ` <span class="tier${ t === 'Pro' ? ' pro' : '' }">${ esc( t ) }</span>` : '';
const id = ( f, k ) => f.anchor || `item-${ k + 1 }`;

const chips = features.map( ( f, k ) => `<a href="#${ esc( id( f, k ) ) }">${ esc( f.title ) }</a>` );
if ( fixes.length ) chips.push( `<a href="#fixed">${ esc( L.fixed ) }</a>` );
const out = [];
out.push( `<p class="lead">${ inl( fm.lead?.value || '' ) }</p>`, `<p class="legend">${ L.legend } · ${ esc( L.zoom ) }</p>`, `<nav class="chips">${ chips.join( '' ) }</nav>` );
features.forEach( ( f, k ) => {
	out.push( `<section id="${ esc( id( f, k ) ) }"><h2>${ inl( f.title ) }${ tier( f.tier ) }</h2>` );
	f.text.forEach( ( t ) => out.push( `<p>${ inl( t ) }</p>` ) );
	out.push( `<figure class="result">${ img( f.keys.result.value ) }</figure>` );
	if ( f.keys.setting ) {
		const [ where, file, alt ] = parts( f.keys.setting.value );
		out.push( `<div class="where"><p><span>${ esc( L.where ) }:</span> ${ inl( where ) }</p>${ img( `${ file } | ${ alt }`, 'small' ) }</div>` );
	}
	out.push( '</section>' );
} );
if ( fixes.length ) {
	out.push( `<section id="fixed"><h2>${ esc( L.fixed ) }</h2>` );
	fixes.forEach( ( f, k ) => {
		const side = ( s, label ) => f.keys[ s ]
			? `<figure>${ img( f.keys[ s ].value ) }<figcaption>${ esc( label ) }</figcaption></figure>`
			: `<figure class="text"><p>${ inl( f.keys[ `${ s }-text` ].value ) }</p><figcaption>${ esc( label ) }</figcaption></figure>`;
		out.push( `<article class="fix" id="${ esc( f.anchor || `fix-${ k + 1 }` ) }"><h3>${ inl( f.title ) }${ tier( f.tier ) }</h3>`,
			`<p>${ inl( f.keys.bug.value ) }</p>` );
		if ( f.keys.how?.value ) out.push( `<p class="how"><span>${ esc( L.how ) }:</span> ${ inl( f.keys.how.value ) }</p>` );
		out.push( `<div class="ba">${ side( 'before', `${ L.before } (${ fm.previous?.value || '' })` ) }${ side( 'after', `${ L.after } (${ fm.version.value })` ) }</div></article>` );
	} );
	out.push( '</section>' );
}
if ( also.length ) out.push( `<section><h2>${ inl( alsoTitle.replace( /^## /, '' ) ) }</h2><ul>${ also.map( ( a ) => `<li>${ inl( a.text ) }</li>` ).join( '' ) }</ul></section>` );
out.push( `<p class="foot">${ esc( L.footer( fm.theme?.value || 'Brandy' ) ) }</p>` );

const tpl = fs.readFileSync( path.join( path.dirname( fileURLToPath( import.meta.url ) ), 'page.html' ), 'utf8' );
const html = tpl.replaceAll( '{{lang}}', esc( fm.lang.value ) ).replaceAll( '{{title}}', esc( fm.title.value ) ).replace( '{{body}}', () => out.join( '\n' ) );
fs.writeFileSync( path.join( dir, 'index.html' ), html );
console.log( path.join( dir, 'index.html' ) );
