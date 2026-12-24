/* Liquid Glass: github.com/bilalgursen/liquid-glass, MIT, (c) 2026 Bilal Abdullah Gursen; its frosted material: Glass HQ, unzoid, ktiays, MIT. Notices: glass-licenses.txt */
(()=>{var Ca=null,no=a=>{let e=Ca.at++;return Ca.cells[e]??=a()},jo=(a,e)=>!a||!e||a.length!==e.length||a.some((r,u)=>!Object.is(r,e[u])),qt=a=>no(()=>({current:a}));var hn=(a,e)=>{let r=no(()=>({effect:!0}));jo(r.deps,e)&&(r.deps=e,Ca.due.push(()=>{r.stop?.(),r.stop=a()??null}))};var oo=a=>({value:a,Provider:({children:e})=>e}),ro=a=>a.value;var On=Symbol("fragment"),Ua=(a,e,r)=>({type:a,props:e,key:r}),so=Ua;function Rn(a,e){if(a==null||typeof a!="object")return;if(Array.isArray(a))return a.forEach(g=>Rn(g,e));let{type:r,props:u}=a;if(r===On)return Rn(u.children,e);if(typeof r=="function")return Rn(r(u),e);if(r==="style"){if(document.querySelector(`style[data-href="${u.href}"]`))return;let g=document.createElement("style");return g.dataset.href=u.href,g.textContent=u.children,document.head.prepend(g)}let s=document.createElement(r),{ref:f,style:x,children:y,...w}=u;for(let[g,d]of Object.entries(w))d!=null&&d!==!1&&s.setAttribute(g,d===!0?"true":d);Object.assign(s.style,x),f&&(f.current=s),e.prepend(s),Ca.nodes.push(s)}function io(a,e,r){let u={cells:[],nodes:[],due:[],at:0};return u.draw=()=>{let s=Ca,f=!u.cells.length;Object.assign(u,{at:0,due:[]}),Ca=u;try{let x=a(e);f&&Rn(x,r)}finally{Ca=s}for(let x of u.due)x()},u.draw(),{update(s){e={...e,...s},u.draw()},remove(){for(let s of u.cells)s.effect&&s.stop?.();for(let s of u.nodes)s.remove()}}}var Ko=["TopLeft","TopRight","BottomRight","BottomLeft"];function lo(a,e,r){let u=a.borderRadius;if(u&&!u.includes("%")&&!u.includes(" ")&&!u.includes("/"))return Math.min(parseFloat(u)||0,e/2,r/2);let s=a.borderTopLeftRadius;return!s.includes("%")&&!s.includes(" ")&&s===a.borderTopRightRadius&&s===a.borderBottomRightRadius&&s===a.borderBottomLeftRadius?Math.min(parseFloat(s)||0,e/2,r/2):Ko.map(f=>{let[x="0",y=x]=a[`border${f}Radius`].split(" ");return{x:Math.max(0,Ra(x,e)),y:Math.max(0,Ra(y,r))}})}var wo=a=>typeof a=="number"?a>0:a.some(e=>e.x>0&&e.y>0),Jo=(a,e)=>typeof a=="number"?Math.max(0,a-e):a.map(r=>({x:Math.max(0,r.x-e),y:Math.max(0,r.y-e)})),_a=a=>!!a&&a!=="transparent"&&!/rgba\(.*,\s*0\)$/.test(a)&&!/\/\s*0\)$/.test(a);function ta(a,e){let r=[],u=0,s=0;for(let f=0;f<a.length;f++){let x=a[f];x==="("?u++:x===")"?u--:x===e&&u===0&&(r.push(a.slice(s,f)),s=f+1)}return r.push(a.slice(s)),r.map(f=>f.trim()).filter(Boolean)}var Ra=(a,e)=>a.endsWith("%")?e*parseFloat(a)/100:parseFloat(a)||0;function Wa(a,e){if(!a)return e/2;let r=/^calc\(([-\d.]+)% ([+-]) ([\d.]+)px\)$/.exec(a);return r?e*Number(r[1])/100+(r[2]==="-"?-1:1)*Number(r[3]):/^-?[\d.]/.test(a)?Ra(a,e):a==="left"||a==="top"?0:a==="right"||a==="bottom"?e:e/2}function Un(a,e,r){let[u,s,f,x]=ta(a," ");return x?[u==="right"?e-Wa(s,e):Wa(s,e),f==="bottom"?r-Wa(x,r):Wa(x,r)]:((u==="top"||u==="bottom"||s==="left"||s==="right")&&([u,s]=[s,u]),[Wa(u,e),Wa(s,r)])}var uo=new WeakMap;function Xa(a,e=""){let r=uo.get(a);if(r&&r.key===e)return r.ok;let u=!1;try{let s=document.createElement("canvas");s.width=s.height=1;let f=s.getContext("2d",{willReadFrequently:!0});f&&(f.drawImage(a,0,0,1,1),f.getImageData(0,0,1,1),u=!0)}catch{}return uo.set(a,{key:e,ok:u}),u}var Nn=new WeakMap;function Wn(a,e){if(a.complete)return a.naturalWidth>0;if(!e)return!1;let r=Nn.get(a);if(!r){let u=r=new Set;Nn.set(a,u),a.addEventListener("load",()=>{Nn.delete(a),u.forEach(s=>s())},{once:!0})}return r.add(e),!1}var Qo=a=>{try{let e=new URL(a,location.href);return e.protocol==="data:"||e.protocol==="blob:"||e.origin===location.origin}catch{return!1}},Ln=new Map;function yo(a){let e=Ln.get(a);return e||(Ln.size>200&&Ln.clear(),e=new Image,Qo(a)||(e.crossOrigin="anonymous"),e.decoding="async",e.src=a,Ln.set(a,e)),e}function co(a,e,r,u,s,f,x){let y=x.objectFit,w=s.w,g=s.h;if(y!=="fill"){let C=Math.min(s.w/r,s.h/u),G=y==="cover"?Math.max(s.w/r,s.h/u):y==="none"?1:y==="scale-down"?Math.min(1,C):C;w=r*G,g=u*G}let[d,b]=Un(x.objectPosition,s.w-w,s.h-g),E=wo(f)||w>s.w+.5||g>s.h+.5;E&&(a.save(),a.beginPath(),a.roundRect(s.x,s.y,s.w,s.h,f),a.clip()),a.drawImage(e,s.x+d,s.y+b,w,g),E&&a.restore()}var ho=new WeakMap,fo=!1;function Zo(a,e,r,u,s,f){if(fo)return;let x=`${r}|${f}|${Math.round(u.w)}x${Math.round(u.h)}`,y=ho.get(e);if(!y||y.key!==x){let w=e.cloneNode(!0),g=[e,...e.querySelectorAll("*")],d=[w,...w.querySelectorAll("*")];g.forEach((E,C)=>{let G=getComputedStyle(E),N=d[C];N.removeAttribute("class"),N.style.fill=G.fill,N.style.stroke=G.stroke,N.style.animation="none"}),w.setAttribute("xmlns","http://www.w3.org/2000/svg"),w.setAttribute("width",String(u.w)),w.setAttribute("height",String(u.h)),w.style.color=r;let b=new Image;b.src=`data:image/svg+xml;charset=utf-8,${encodeURIComponent(new XMLSerializer().serializeToString(w))}`,y={key:x,image:b},ho.set(e,y)}Wn(y.image,s)&&(Xa(y.image)?a.drawImage(y.image,u.x,u.y,u.w,u.h):fo=!0)}function mo(a,e){let r=[];for(let u of a){let s=ta(u," "),f=[];for(;s.length&&/^-?[\d.]+(%|px)$/.test(s[s.length-1]);)f.unshift(s.pop());if(!s.length)continue;let x=s.join(" ").replace(/currentcolor/gi,e);f.length||r.push({color:x,at:null,px:!1});for(let y of f)r.push({color:x,at:parseFloat(y),px:y.endsWith("px")})}return r.length>1?r:null}function vo(a,e){let r=/^url\((['"]?)(.*)\1\)$/.exec(a);if(r)return{kind:"url",src:r[2]};let u=/^(repeating-)?(linear|radial)-gradient\(([\s\S]*)\)$/.exec(a);if(!u)return null;let s=!!u[1],f=ta(u[3],","),x=f[0]??"",y=x.replace(/\bin\s+[\w-]+(\s+\w+\s+hue)?/i,"").trim(),w=y===""&&x!=="";if(u[2]==="linear"){let G=Math.PI,N="",$=w;if(/^to\s/.test(y)){let ae=/top/.test(y)?"t":/bottom/.test(y)?"b":"",T=/left/.test(y)?"l":/right/.test(y)?"r":"";ae&&T?N=ae+T:G={t:0,r:Math.PI/2,b:Math.PI,l:Math.PI*1.5}[ae||T]??Math.PI,$=!0}else if(/^-?[\d.]+(deg|grad|rad|turn)$/.test(y)){let ae=parseFloat(y);G=y.endsWith("turn")?ae*Math.PI*2:y.endsWith("grad")?ae*Math.PI/200:y.endsWith("rad")?ae:ae*Math.PI/180,$=!0}let Q=mo($?f.slice(1):f,e);return Q&&{kind:"linear",repeating:s,stops:Q,angle:G,corner:N}}let g=w||/^(circle|ellipse|closest-|farthest-|at\s|-?[\d.]+(px|%))/.test(y),[d="",b="center"]=g?y.split(/\s*\bat\s+/):[],E=d.match(/-?[\d.]+(px|%)/g)??[],C=mo(g?f.slice(1):f,e);return C&&{kind:"radial",repeating:s,stops:C,circle:/circle/.test(d)||E.length===1,extent:/(closest|farthest)-(side|corner)/.exec(d)?.[0]??"farthest-corner",size:E,at:b}}var Fn=new Map;function er(a){let e=a.backgroundImage,r=/currentcolor/i.test(e)?`${e}|${a.color}`:e,u=Fn.get(r);return u||(Fn.size>300&&Fn.clear(),u=ta(e,",").map(s=>vo(s,a.color)),Fn.set(r,u)),u}function po(a){let e=/^rgba?\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)/.exec(a);if(e)return`rgba(${e[1]}, ${e[2]}, ${e[3]}, 0)`;let r=/^([a-z-]+\([^/)]+?)\s*(\/[^)]*)?\)$/.exec(a);return r?`${r[1]} / 0)`:a}function go(a,e,r,u=1){let s=a.map(d=>d.at===null?null:d.px?d.at/Math.max(e,1e-6):d.at/100);s[0]===null&&(s[0]=0),s[s.length-1]===null&&(s[s.length-1]=1);for(let d=1;d<s.length;d++){if(s[d]===null){let b=d;for(;s[b]===null;)b++;let E=s[d-1],C=Math.max(s[b],E);for(let G=d;G<b;G++)s[G]=E+(C-E)*(G-d+1)/(b-d+1)}s[d]=Math.max(s[d],s[d-1])}let f=[];a.forEach((d,b)=>{let E=s[b],C=a[b-1],G=a[b+1],N=!_a(d.color),$=N&&!!C&&_a(C.color),Q=N&&!!G&&_a(G.color);$&&f.push([E,po(C.color)]),Q&&f.push([E,po(G.color)]),!$&&!Q&&f.push([E,d.color])});let x=f[0][0],y=f[f.length-1][0],w=y-x;if(r&&w>1e-4){let d=Math.floor(-x/w),b=Math.ceil((u-x)/w)-d;if(b>200)return null;let E=f;f=[];for(let C=d;C<d+b;C++)for(let[G,N]of E)f.push([G+C*w,N]);x+=d*w,y=x+b*w}let g=Math.max(y-x,.02/Math.max(e,1e-6));return{from:x,to:x+g,stops:f.map(([d,b])=>[Math.min(1,Math.max(0,(d-x)/g)),b])}}function Mo(a,e,r,u){if(e.kind==="linear"){let G=e.angle;if(e.corner){let D=Math.atan2(u,r);G={tr:D,br:Math.PI-D,bl:Math.PI+D,tl:-D}[e.corner]??D}let N=Math.sin(G),$=Math.cos(G),Q=Math.abs(r*N)+Math.abs(u*$),ae=go(e.stops,Q,e.repeating);if(!ae)return;let T=D=>r/2+N*Q*(D-.5),k=D=>u/2-$*Q*(D-.5),V=a.createLinearGradient(T(ae.from),k(ae.from),T(ae.to),k(ae.to));for(let[D,se]of ae.stops)V.addColorStop(D,se);a.fillStyle=V,a.fillRect(0,0,r,u);return}let[s,f]=Un(e.at,r,u),x=[Math.abs(s),Math.abs(r-s)],y=[Math.abs(f),Math.abs(u-f)],w=e.extent.startsWith("closest")?Math.min:Math.max,g=w(...x),d=w(...y);if(e.size.length?(g=Ra(e.size[0],r),d=e.size[1]?Ra(e.size[1],u):g):e.circle?g=d=e.extent.endsWith("corner")?Math.hypot(g,d):w(g,d):e.extent.endsWith("corner")&&(g*=Math.SQRT2,d*=Math.SQRT2),g<.01||d<.01)return;let b=go(e.stops,g,e.repeating,Math.hypot(Math.max(...x)/g,Math.max(...y)/d));if(!b)return;let E=Math.max(0,g*b.from),C=a.createRadialGradient(0,0,E,0,0,Math.max(g*b.to,E+.001));for(let[G,N]of b.stops)C.addColorStop(G,N);a.save(),a.translate(s,f),a.scale(1,d/g),a.fillStyle=C,a.fillRect(-s,-f*g/d,r,u*g/d),a.restore()}function tr(a,e,r,u,s){let f=er(e),x=ta(e.backgroundSize,","),y=ta(e.backgroundPosition,","),w=ta(e.backgroundRepeat,",");for(let g=f.length-1;g>=0;g--){let d=f[g];if(!d)continue;let b=null,E=r.w,C=r.h;if(d.kind==="url"){if(b=yo(d.src),!Wn(b,s)||!Xa(b))continue;E=b.naturalWidth,C=b.naturalHeight}let G=x[g%x.length]??"auto";if(G==="cover"||G==="contain"){let ie=(G==="cover"?Math.max:Math.min)(r.w/E,r.h/C);E*=ie,C*=ie}else{let[ie="auto",ve="auto"]=ta(G," "),Pe=E/C;ie!=="auto"&&(E=Ra(ie,r.w)),ve!=="auto"&&(C=Ra(ve,r.h)),b&&ie!=="auto"&&ve==="auto"&&(C=E/Pe),b&&ie==="auto"&&ve!=="auto"&&(E=C*Pe)}if(!(E>=.5&&C>=.5))continue;let[N,$]=Un(y[g%y.length]??"0% 0%",r.w-E,r.h-C),Q=w[g%w.length]??"repeat",[ae,T=ae]=Q.split(" "),k=Q!=="repeat-y"&&ae!=="no-repeat",V=Q!=="repeat-x"&&T!=="no-repeat",D=r.x+N,se=r.y+$,Z=k?Math.floor((u.x-D)/E):0,ue=k?Math.floor((u.x+u.w-D-.01)/E):0,Ce=V?Math.floor((u.y-se)/C):0,Ae=V?Math.floor((u.y+u.h-se-.01)/C):0;if(!((ue-Z+1)*(Ae-Ce+1)>400))try{for(let ie=Ce;ie<=Ae;ie++)for(let ve=Z;ve<=ue;ve++)a.save(),a.translate(D+ve*E,se+ie*C),b?a.drawImage(b,0,0,E,C):Mo(a,d,E,C),a.restore()}catch{a.restore()}}}function ar(a,e,r,u,s,f,x,y){let w=e.textContent??"",g=w.replace(/\s+/g," ").trim();if(!g)return;y.selectNodeContents(e);let d=[...y.getClientRects()].filter(T=>T.width>.5);if(!d.some(x))return;let b=r.textTransform;b==="uppercase"?g=g.toLocaleUpperCase(f):b==="lowercase"?g=g.toLocaleLowerCase(f):b==="capitalize"&&(g=g.replace(/(^|\s)(\S)/g,(T,k,V)=>k+V.toUpperCase()));let E=r.direction==="rtl";a.font=`${r.fontStyle} ${r.fontWeight} ${r.fontSize} ${r.fontFamily}`,"letterSpacing"in a&&(a.letterSpacing=r.letterSpacing==="normal"?"0px":r.letterSpacing),a.direction=E?"rtl":"ltr",a.textAlign="left",a.fillStyle=r.color,a.textBaseline="alphabetic";let C=a.measureText("Hg\u0130\u015F"),G=C.fontBoundingBoxAscent,N=C.fontBoundingBoxDescent,$=a.measureText(" ").width,Q=g.split(" "),ae=0;return d.forEach((T,k)=>{let V="";if(k===d.length-1)V=Q.slice(ae).join(" ");else for(;ae<Q.length;){let Z=V?`${V} ${Q[ae]}`:Q[ae];if(V&&a.measureText(Z).width>T.width+1)break;V=Z,ae++}if(!V||!x(T))return;let D=k===0&&!E&&/^\s/.test(w)&&T.width-a.measureText(V).width>$*.5?$:0,se=T.top-s+(T.height-(G+N))/2+G;a.fillText(V,T.left-u+D,se)}),d}var ea;function nr(a,e,r,u){let s=a.getTransform(),f=s.a,x=s.d,y=Math.max(0,Math.floor(e.x*f+s.e)),w=Math.max(0,Math.floor(e.y*x+s.f)),g=Math.min(a.canvas.width,Math.ceil((e.x+e.w)*f+s.e))-y,d=Math.min(a.canvas.height,Math.ceil((e.y+e.h)*x+s.f))-w;if(g<1||d<1)return;let b=Math.ceil(u*f*3);ea??=document.createElement("canvas"),ea.width=g+2*b,ea.height=d+2*b;let E=ea.getContext("2d");E&&(E.imageSmoothingEnabled=!1,E.drawImage(a.canvas,y,w,g,d,b,b,g,d),E.drawImage(ea,b,b,1,d,0,b,b,d),E.drawImage(ea,b+g-1,b,1,d,b+g,b,b,d),E.drawImage(ea,0,b,g+2*b,1,0,0,g+2*b,b),E.drawImage(ea,0,b+d-1,g+2*b,1,0,b+d,g+2*b,b),a.save(),a.beginPath(),a.roundRect(e.x,e.y,e.w,e.h,r),a.clip(),a.setTransform(1,0,0,1,0,0),a.globalAlpha=1,a.clearRect(y,w,g,d),a.filter=`blur(${u*f}px)`,a.drawImage(ea,y-b,w-b),a.restore())}function or(a,e){let r=a.maskImage||a.webkitMaskImage;if(!r||r==="none"||!r.includes("gradient(")||ta(r,",").length!==1)return null;let u=a.maskSize||"auto",s=a.maskPosition||"0% 0%";if(u!=="auto"&&u!=="auto auto"||!/^(0%|0px) (0%|0px)$/.test(s))return null;let x=/gradient\(\s*(to\s+(left|right)\s*,|(90|270|-90)deg)/.test(r)?e.w:e.h,y=r.replace(/calc\(\s*(-?[\d.]+)%\s*([+-])\s*([\d.]+)px\s*\)/g,(g,d,b,E)=>`${x*Number(d)/100+(b==="-"?-1:1)*Number(E)}px`);if(y.includes("calc("))return null;let w=vo(y,a.color);return w&&w.kind!=="url"?w:null}var rr=[],zn=0;function sr(a,e,r,u){let s=a.getTransform(),f=Math.max(0,Math.floor(e.x*s.a+s.e)),x=Math.max(0,Math.floor(e.y*s.d+s.f)),y=Math.min(a.canvas.width,Math.ceil((e.x+e.w)*s.a+s.e))-f,w=Math.min(a.canvas.height,Math.ceil((e.y+e.h)*s.d+s.f))-x;if(y<1||w<1)return;let g=rr[zn]??=[document.createElement("canvas"),document.createElement("canvas")],d=g.map(C=>(C.width=y,C.height=w,C.getContext("2d"))),[b,E]=d;if(!b||!E)return void u();b.drawImage(a.canvas,f,x,y,w,0,0,y,w),a.save(),a.beginPath(),a.rect(e.x,e.y,e.w,e.h),a.clip(),zn++;try{u()}finally{zn--,a.restore()}E.drawImage(a.canvas,f,x,y,w,0,0,y,w);try{for(let[C,G]of[[b,"destination-out"],[E,"destination-in"]])C.globalCompositeOperation=G,C.setTransform(s.a,0,0,s.d,s.e-f+e.x*s.a,s.f-x+e.y*s.d),Mo(C,r,e.w,e.h),C.setTransform(1,0,0,1,0,0),C.globalCompositeOperation="source-over"}catch{return}a.save(),a.setTransform(1,0,0,1,0,0),a.globalAlpha=1,a.filter="none",a.clearRect(f,x,y,w),a.drawImage(g[0],f,x),a.globalCompositeOperation="lighter",a.drawImage(g[1],f,x),a.restore()}function ir(a,e){let r=a.position!=="static",u=(r||e)&&a.zIndex!=="auto"&&parseInt(a.zIndex,10)||0;return u?[u<0?0:3,u]:[r||a.opacity!=="1"||a.transform!=="none"||a.filter!=="none"||a.isolation==="isolate"||(a.backdropFilter||"none")!=="none"?2:1,0]}function lr(a,e){if(!a||a==="none")return null;let r=/^path\((?:[a-z-]+\s*,\s*)?["'](.*)["']\)$/s.exec(a);if(r){let N=new Path2D;return N.addPath(new Path2D(r[1]),new DOMMatrix().translate(e.x,e.y)),N}let u=/^inset\((.*)\)$/s.exec(a);if(!u)return null;let[s,f=""]=u[1].split(/\s+round\s+/),x=(N,$)=>N.endsWith("%")?parseFloat(N)/100*$:parseFloat(N)||0,y=s.trim().split(/\s+/),w=x(y[0],e.h),g=x(y[1]??y[0],e.w),d=x(y[2]??y[0],e.h),b=x(y[3]??y[1]??y[0],e.w),E=Math.max(0,e.w-b-g),C=Math.max(0,e.h-w-d),G=new Path2D;return G.roundRect(e.x+b,e.y+w,E,C,Math.min(f?x(f.trim().split(/\s+/)[0],Math.min(E,C)):0,E/2,C/2)),G}var ur=["Top","Right","Bottom","Left"],Ha=(a,e)=>[2*a[0]-e[0],2*a[1]-e[1]],bo=a=>a.width<=0||a.height<=0||a.width<=1&&a.height<=1,In;function cr(a){if(In?.of===a)return In.is;let e;try{e=Intl.getCanonicalLocales(a)[0]}catch{}return In={of:a,is:e},e}var xo=4;function Hn(a,e,r){let{origin:u,region:s,pinnedIn:f,skip:x,onStale:y,cacheKey:w=document.documentElement.className,found:g}=r,d=u.left,b=u.top,E=[],C=T=>!s||T.right>s.left&&T.left<s.right&&T.bottom>s.top&&T.top<s.bottom,G=cr(document.documentElement.lang),N=document.createRange(),$=(T,k,V=!1,D=getComputedStyle(T),se)=>{if(x?.(T))return;let Z=D.display;if(Z==="none"||D.visibility==="hidden")return;let ue=k*Number(D.opacity);if(ue<.01)return;let Ce=V||T===e?"":D.position;if(Ce==="fixed"||Ce==="sticky"){E.push({element:T,opacity:k}),g?.pinned.push(T);return}let Ae=()=>{let pe=/flex|grid/.test(Z),K=[];if(D.contentVisibility==="hidden")return;let yt=T instanceof HTMLDetailsElement&&!T.open?T.querySelector(":scope > summary"):void 0;for(let ce of T.childNodes){if(yt!==void 0&&ce!==yt)continue;if(!(ce instanceof Element)){K.push({node:ce,childStyle:null,layer:1,z:0});continue}let ne=getComputedStyle(ce),ge,tt=ne.position;if(tt!=="fixed"&&tt!=="sticky"&&ne.display!=="contents"&&(ge=ce.getBoundingClientRect(),bo(ge)||!C(ge)))continue;let[J,ot]=ir(ne,pe);K.push({node:ce,childStyle:ne,layer:J,z:ot,rect:ge})}K.sort((ce,ne)=>ce.layer-ne.layer||ce.z-ne.z);for(let{node:ce,childStyle:ne,rect:ge}of K)if(ne)$(ce,ue,!1,ne,ge);else if(ce.nodeType===Node.TEXT_NODE){a.globalAlpha=ue;let tt=ar(a,ce,D,d,b,G,C,N),J=g?.within;J&&!g.text&&tt&&_a(D.color)&&(g.text=tt.some(ot=>Math.min(ot.right,J.right)-Math.max(ot.left,J.left)>xo&&Math.min(ot.bottom,J.bottom)-Math.max(ot.top,J.top)>xo))}};if(Z==="contents"){Ae();return}let ie=se??T.getBoundingClientRect();if(bo(ie)||!C(ie))return;if(g){if(V)g.touched=!0;else if(!g.loose){let pe=T.style;g.loose=D.animationName!=="none"||D.backgroundImage!=="none"&&D.backgroundAttachment.includes("fixed")||!!pe&&!!(pe.transform||pe.translate||pe.rotate||pe.scale)}}let ve={x:ie.left-d,y:ie.top-b,w:ie.width,h:ie.height},Pe=lr(D.clipPath,ve);Pe&&(a.save(),a.clip(Pe));try{let pe=or(D,ve);pe?sr(a,ve,pe,()=>ae(T,D,ie,ve,ue,Ae,Z==="inline")):ae(T,D,ie,ve,ue,Ae,Z==="inline")}finally{Pe&&a.restore()}},Q=(T,k,V)=>{let D=T.backgroundClip!=="text",se=D?T.backgroundColor:"";if(D&&_a(se)&&(a.beginPath(),a.roundRect(k.x,k.y,k.w,k.h,V()),a.fillStyle=se,a.fill()),D&&T.backgroundImage!=="none"){let Z={...k};s&&(Z.x=Math.max(k.x,s.left-d),Z.y=Math.max(k.y,s.top-b),Z.w=Math.min(k.x+k.w,s.right-d)-Z.x,Z.h=Math.min(k.y+k.h,s.bottom-b)-Z.y);let ue=T.backgroundAttachment.includes("fixed")?{x:-d,y:-b,w:innerWidth,h:innerHeight}:k;a.save(),a.beginPath(),a.roundRect(k.x,k.y,k.w,k.h,V()),a.clip(),tr(a,T,ue,Z,y),a.restore()}if(T.borderWidth!=="0px"){let Z=ur.map(K=>({width:parseFloat(T[`border${K}Width`])||0,line:T[`border${K}Style`],color:T[`border${K}Color`]})),[ue,Ce,Ae,ie]=Z.map(K=>K.width),ve=Z.every(K=>K.width===ue&&K.line===Z[0].line&&K.color===Z[0].color),Pe=[[k.x,k.y],[k.x+k.w,k.y],[k.x+k.w,k.y+k.h],[k.x,k.y+k.h]],pe=[[k.x+ie,k.y+ue],[k.x+k.w-Ce,k.y+ue],[k.x+k.w-Ce,k.y+k.h-Ae],[k.x+ie,k.y+k.h-Ae]];Z.forEach(({width:K,line:yt,color:ce},ne)=>{if(!(!(K>0)||yt==="none"||!_a(ce)||ve&&ne>0)){if(a.save(),a.beginPath(),ve)a.roundRect(k.x+K/2,k.y+K/2,k.w-K,k.h-K,Jo(V(),K/2));else{let[ge,tt,J,ot]=[Pe[ne],Pe[(ne+1)%4],pe[(ne+1)%4],pe[ne]];wo(V())&&(a.roundRect(k.x,k.y,k.w,k.h,V()),a.clip(),a.beginPath());for(let[Dt,Ba]of[Ha(ge,ot),Ha(tt,J),Ha(J,tt),Ha(ot,ge)])a.lineTo(Dt,Ba);a.clip(),a.beginPath();let Gt=[(ge[0]+ot[0])/2,(ge[1]+ot[1])/2],na=[(tt[0]+J[0])/2,(tt[1]+J[1])/2];a.moveTo(...Ha(Gt,na)),a.lineTo(...Ha(na,Gt))}a.lineWidth=K,a.strokeStyle=ce,a.setLineDash(yt==="dashed"?[4,3]:[]),a.stroke(),a.restore()}})}},ae=(T,k,V,D,se,Z,ue)=>{let Ce,Ae=()=>Ce??=lo(k,V.width,V.height),ie=/blur\(([\d.]+)px\)/.exec(k.backdropFilter);ie&&nr(a,D,Ae(),Number(ie[1])),a.globalAlpha=se;let ve=ue?T.getClientRects():void 0;if(ve&&ve.length>1){let pe=(k.boxDecorationBreak||k.getPropertyValue("-webkit-box-decoration-break"))==="clone",K=k.direction==="rtl",yt=0;for(let ne of ve)yt+=ne.width;let ce=0;for(let ne of ve){let ge={x:ne.left-d,y:ne.top-b,w:ne.width,h:ne.height};a.save(),a.beginPath(),a.rect(ge.x,ge.y,ge.w,ge.h),a.clip(),pe||(ge.x-=K?yt-ce-ne.width:ce,ge.w=yt),ce+=ne.width;let tt;Q(k,ge,()=>tt??=lo(k,ge.w,ge.h)),a.restore()}}else Q(k,D,Ae);if(T instanceof SVGSVGElement){Zo(a,T,k.color,D,y,w);return}if(T instanceof HTMLCanvasElement){T.width&&T.height&&Xa(T)&&a.drawImage(T,D.x,D.y,D.w,D.h);return}if(T instanceof HTMLImageElement){let pe=T.currentSrc||T.src;if(!pe)return;let K=T.complete&&T.naturalWidth&&Xa(T,pe)?T:yo(pe);Wn(K,y)&&Xa(K,pe)&&co(a,K,K.naturalWidth,K.naturalHeight,D,Ae(),k);return}if(T instanceof HTMLVideoElement){T.readyState>=2&&T.videoWidth&&Xa(T,T.currentSrc)&&co(a,T,T.videoWidth,T.videoHeight,D,Ae(),k);return}let Pe=T!==e&&k.overflow!=="visible"&&T!==document.body&&T!==document.documentElement;Pe&&(a.save(),a.beginPath(),a.roundRect(D.x,D.y,D.w,D.h,Ae()),a.clip()),Z(),Pe&&a.restore()};$(e,1);for(let T=0;T<E.length;T++){if(f){let k=E[T].element.getBoundingClientRect();if(!(k.right>f.left&&k.left<f.right&&k.bottom>f.top&&k.top<f.bottom))continue}$(E[T].element,E[T].opacity,!0)}a.globalAlpha=1}function So(a,e,r,u,s){Hn(a,e,{...s,origin:r,region:{left:r.left-u,top:r.top-u,right:r.left+r.width+u,bottom:r.top+r.height+u}})}function Pt(a,e,{omega:r,zeta:u},s){let f=a.x-e;if(u>.9995){let w=a.v+r*f,g=Math.exp(-r*s);a.x=e+(f+w*s)*g,a.v=(a.v-r*w*s)*g}else{let w=r*Math.sqrt(1-u*u),g=(a.v+u*r*f)/w,d=Math.exp(-u*r*s),b=Math.cos(w*s),E=Math.sin(w*s),C=(f*b+g*E)*d;a.x=e+C,a.v=d*w*(g*b-f*E)-u*r*C}let x=Math.max(1,Math.abs(e)),y=Math.abs(a.x-e)<5e-4*x&&Math.abs(a.v)<.005*x;return y&&(a.x=e,a.v=0),!y}var La={amount:3.55,stack:3,select:.45,selectReach:1.6,selectSpread:1.2,selectLeave:.5,reach:1.65,spread:3,hold:.2,riseSpeed:60,fadeSpeed:5.5,spreadSpeed:5,cover:.9,coverUntil:.1,coverFadeSpeed:10,halo:.35},te={line:1,band:.7,depth:.58,fall:1,soft:1,gain:1.8,dim:.65,under:.08,underFull:.24,reach:.55,reachMin:24,reachMax:96,near:.25,mid:.35,far:.4,bounce:.6,tint:1,fade:600},fn={...La,reach:.7,spread:.7,riseSpeed:24,coverUntil:.5},dr={hold:.05,riseSpeed:90,fadeSpeed:11,spreadSpeed:10},ko={...La,stack:3.5,hold:.5},Lr={...fn,stack:ko.stack,hold:ko.hold},ht={on:!0,strength:.3,strengthDark:.16,press:1,size:.9,sizeMin:36,sizeMax:180,rise:.24,riseBounce:.2,fade:.42},Ut={press:{omega:16,zeta:.6},hoverX:{omega:17,zeta:.42},hoverY:{omega:12,zeta:.34},dropletOut:{omega:5,zeta:.72},dropletIn:{omega:13,zeta:.7},budBody:{omega:9,zeta:.6},budOut:{omega:10.8,zeta:.75},budIn:{omega:31.46,zeta:1},slide:{omega:14,zeta:.75},drag:{omega:40,zeta:.999}},Te={on:!0,smallUntil:72,smallReach:4,smallReachPerPx:.15,reach:3,reachPerPx:.04,reachMax:10,resistance:.55,follow:.18,followPerPx:5e-4,release:.5,releaseBounce:.42,stretch:.5,stretchPerSpeed:7e-5,stretchPerDrift:5e-5,smallStretchMax:.2,stretchMax:.12,driftIn:12,driftOut:10},Vt={on:!0,reach:1.2,reachMin:2,reachMax:6,light:.07,lightFade:1};function _n(a){return Vt.on?Math.min(Math.max(Vt.reach*a,Vt.reachMin),Math.max(Vt.reachMin,Vt.reachMax)):0}var Wt={wait:.117,lead:.05,stagger:.02,from:.5,seed:.35,grown:.55,grownStep:.05,overshoot:.06,softness:.26},Xn=new WeakSet;var Ro=`[data-glass-tempo=quick]{--glass-swap-time:.25s;--glass-swap-ease:cubic-bezier(0.23,1,0.32,1);--glass-letter-time:.25s;--glass-letter-ease:cubic-bezier(0.23,1,0.32,1)}
[data-glass-tempo=default]{--glass-swap-time:.38s;--glass-swap-ease:cubic-bezier(.2,.8,.2,1);--glass-letter-time:.4s;--glass-letter-ease:ease-out}`;function Eo(a,e,r=.55){return e>0?Math.sign(a)*e*(1-1/(Math.abs(a)*r/e+1)):0}var Ue=(a,e,r)=>a+(e-a)*r,O=(a,e=0,r=1)=>Math.max(e,Math.min(r,a)),It=(a,e,r)=>{let u=O((r-a)/(e-a));return u*u*(3-2*u)},Fa=(a,e,r)=>[Ue(a[0],e[0],r),Ue(a[1],e[1],r),Ue(a[2],e[2],r)],Lo=a=>`rgb(${Math.round(a[0]*255)} ${Math.round(a[1]*255)} ${Math.round(a[2]*255)})`,hr=a=>!!a&&a!=="transparent"&&!/rgba\(.*,\s*0\)$/.test(a)&&!/\/\s*0\)$/.test(a);function Fo(a){for(let e=a;e;e=e.parentElement){let r=getComputedStyle(e).backgroundColor;if(hr(r))return r}return getComputedStyle(document.documentElement).colorScheme.includes("dark")?"black":"white"}var $a=120,To=["uDrops[0]","uDrops[1]","uDrops[2]","uDrops[3]"],fr=`#version 300 es
in vec2 a;
void main() { gl_Position = vec4(a, 0.0, 1.0); }
`,mr=`#version 300 es
precision highp float;
uniform sampler2D uWas, uNext;
uniform vec4 uMix;
out vec4 o;
void main() {
  vec2 st = gl_FragCoord.xy / vec2(textureSize(uNext, 0)) + uMix.xy;
  o = mix(textureLod(uWas, st, 0.0), texelFetch(uNext, ivec2(gl_FragCoord.xy), 0), uMix.z);
}
`,Co=`#version 300 es
precision highp float;
uniform vec2 uSize, uCenter, uHalf, uLightDir, uRoom;
uniform float uUnit, uDevicePx, uRadius, uBevel, uBodyX, uBand, uFieldRadius;
// The body's four corners, where they differ (GlassLens.corners): top left, top right, bottom
// right, bottom left. uCorners is their radius, uFieldCorners the radius the bend follows at each
// (as uRadius and uFieldRadius, which all four equal on every other glass).
uniform vec4 uCorners, uFieldCorners;
uniform vec3 uDrop;
// More droplets (GlassLens.droplets), four at most: centre, radius, bridge softness.
uniform vec4 uDrops[4];
uniform float uDropCount;
uniform vec4 uBlob;
uniform vec2 uBlobShape, uBlobNeck, uBlobFade;
uniform float uRim, uCaustic, uInner, uTopRefl, uTopBase, uRimWidth, uFresnel;
uniform float uShadow, uShadowSoft, uShadowOffset, uShadowFlush;
uniform float uLightMix, uEdgeClear;
uniform vec3 uSurface, uColor, uBorder;
uniform float uBorderWidth, uBorderAlpha;
// An outline (GlassLens.outline): its colour and opacity, and its width.
uniform vec4 uOutline;
uniform float uOutlineWidth;
uniform sampler2D uBack, uFront;
uniform float uTextured, uRefract, uMag, uDisp, uBlurCenter, uBlurEdge, uBlurShift, uFrost, uFrostBlur, uFrostMix;
uniform float uFrostEdge, uSaturation, uBendCurve, uEdgeBand;
uniform vec2 uRadial;
uniform vec4 uBezel;
uniform float uBezelShine;
#ifdef FACE
uniform vec4 uTab;
uniform vec4 uFace, uFaceBend, uFaceLight, uFaceCast;
// How much its light leans to the pointer's side; under 0, the light is the kit's own.
uniform float uFaceAim;
// How much of the glass is the face (under 1: laid over the lens's own), how far its frost gathers,
// and how far past the body it fades out over a blob.
uniform vec3 uFaceMore;
// Coloured glass: its colour and how much of it. How far the rim parts the colours; 1 = corners that ease into the edges.
uniform vec4 uFaceTint;
uniform vec2 uFaceMade;
// The frame of a Card on another glass (GlassLens.frame): its light, its dark line; how much of it the body takes; 1 = there is one.
uniform vec4 uFrame;
uniform vec2 uFrameOn;
#endif
uniform vec4 uGlow;
uniform vec2 uGlowHalo;
uniform float uGlowBlob;
uniform vec4 uLight;
uniform vec4 uBlobMat;
uniform vec4 uBlobLine;
uniform vec4 uBlobLook;
// The frost of large glass, worked out beforehand at a fraction of the size (FROST_PASS in the
// engine). uFrostPass.x: 0 = no such picture, the frost is worked out here as ever; 1 = this draw
// is that picture; 2 = this draw reads it. Then how many pixels one of its texels covers each
// way, and 1 / (that x the picture's size), to find a pixel in it.
uniform sampler2D uFrostPic;
uniform vec4 uFrostPass;
// How many halvings smaller the picture of the page was painted (BACK_SKIP in the engine): its
// mip levels are read that many lower.
uniform float uBackSkip;
uniform float uCssPx;
uniform sampler2D uAround;
uniform vec4 uAroundBox;
uniform float uAroundScale, uReach;
uniform vec4 uMirror, uSeen;
uniform vec2 uBounce;
uniform float uFall, uSoft;
uniform vec2 uUnder;
// The glass this one melts into (COHESION), up to four, in this glass's design units. uNear: centre
// (from the lens centre) and half size. uNearShape: corner radius, the radius its bend follows (as
// uFieldRadius), the bridge's softness, bevel. What the two share across the bridge: uNearTint
// (tint colour and how much of it covers clear glass, or the colour of tinted glass), uNearLine
// (rim line colour and opacity), uNearLook (bend, 1 = clear, rim line width, cursor light angle),
// uNearShade (shadow, its softness and offset, its design unit in this glass's), uNearMirror (as
// uMirror.z, uReach and uSoft, and how much it mirrors, \xD7 this glass's) and the light of a press,
// uNearGlow and uNearLight (as uGlow and uLight).
// uNearPair: 1 = that glass's canvas lies over this one's; how joined the two are (0 = apart, 1 =
// the bridge between them has some body: the light of a press on either fills both).
uniform float uNearCount;
uniform vec4 uNear[4], uNearShape[4], uNearTint[4], uNearLine[4], uNearLook[4], uNearShade[4], uNearMirror[4], uNearGlow[4], uNearLight[4];
uniform vec2 uNearPair[4];
// How far the light of a press runs into the glass it reaches before it has faded (\xD7 its half height).
uniform float uNearFade;
out vec4 outColor;

// design units -> texture uv (textures are uploaded flipped: top row at v = 1)
vec2 toUv(vec2 d) {
  vec2 q = d * uUnit;
  return clamp(vec2(q.x / uSize.x, 1.0 - q.y / uSize.y), vec2(0.0005), vec2(0.9995));
}
vec3 backdrop(vec2 st, float lod) {
  vec4 c = textureLod(uBack, st, max(lod - uBackSkip, 0.0));
  return c.rgb + (1.0 - c.a) * uSurface;
}
// What surrounds the glass (GlassLens.reflection), at a point of the canvas in design units and
// blurred over spread. Where the picture is empty, or there is none, it is the surface colour.
vec3 around(vec2 d, float spread) {
  vec2 st = clamp((d - uAroundBox.xy) / uAroundBox.zw, vec2(0.002), vec2(0.998));
  vec4 c = textureLod(uAround, vec2(st.x, 1.0 - st.y), log2(max(spread * uAroundScale, 1.0)));
  return c.rgb + (1.0 - c.a) * uSurface;
}
#ifdef FACE
// The lifted lens of a tab bar (GlassTabBar): the optics of github.com/unzoid/liquid-glass (MIT,
// notice in glass-tab-bar-motion.ts), its numbers as they stand, in CSS px. Two rays per point:
// the bar and the page behind it pass round the lens, not magnified, pushed out past the rim
// they were near (so the bar's own edge bends in towards the middle), while the labels on the
// front layer are magnified and curl in at the rim.
// uTab: how far the lens is up, its size with it, the magnification, 1 = dark glass.
float tabProfile(float within, float band) {
  float t = clamp(within / max(band, 1e-4), 0.0, 1.0);
  return 1.0 - sqrt(t * (2.0 - t));
}
float faceCover(float d, float px) {
  return 1.0 - smoothstep(-0.8 * px, 0.8 * px, d);
}
// A thin line that fades out from the edge towards positive d.
float faceLine(float d, float width, float px) {
  float line = 7.0 * (faceCover(d - width * 0.173, px) + faceCover(d - width * 0.827, px)) + 16.0 * faceCover(d - width * 0.5, px);
  return max(line / 30.0 - faceCover(d, px), 0.0);
}
// A gaussian edge: 0 far below x, 1 far above it.
float faceEdge(float x) {
  float a = abs(x) * 0.70710678;
  float t = 1.0 + a * (0.278393 + a * (0.230389 + a * (0.000972 + a * 0.078108)));
  float t2 = t * t;
  return 0.5 * (1.0 + sign(x) * (1.0 - 1.0 / (t2 * t2)));
}
float faceLuma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
// The light on a frosted face, from straight above: a faint shade inside the lit edge and along
// the flanks, a sheen just inside the top and the bottom, and a thin line of light on the rim.
vec3 faceFinish(vec3 seen, vec2 n, float d, float px, vec2 light, float follow) {
  // (Below 0: the kit's own light is laid on it instead, in main.)
  if (d <= -18.0 || follow < 0.0) return seen;
  float depth = max(-d, 0.0);
  // (follow: how much of it comes from the pointer's side, on the glass that asks for it.)
  vec2 from = normalize(mix(vec2(0.0, -1.0), uLightDir, follow) + vec2(1e-4, 0.0));
  float facing = follow > 0.0 ? dot(n, from) : -n.y;
  float flank = 1.0 - abs(facing);
  float bump = depth < 7.0 ? smoothstep(0.0, 7.0, depth) : 1.0 - smoothstep(7.0, 18.0, depth);
  seen *= 1.0 - 0.019 * (max(facing, 0.0) * bump + flank * (1.0 - smoothstep(5.0, 17.0, depth)));
  float shine = abs(facing * facing * facing);
  // The side the pointer is on is the lit one, the far side only answers it.
  shine *= mix(1.0, facing > 0.0 ? 2.8 : 0.6, follow);
  seen += (1.0 - seen) * light.y * shine * max(1.0 - depth / 6.0, 0.0);
  return min(seen + light.x * shine * faceLine(-d, 1.02, px) / max(faceCover(d, px), 1e-4), vec3(1.0));
}
// The dark line just outside the rim, over what lies there: darkest on the flanks.
float faceHairline(vec3 page, vec2 n, float d, float px, vec2 dark) {
  return faceLine(d, 0.85, px) * min(dark.x * mix(dark.y, 1.0, 1.0 - abs(n.y)) / max(faceLuma(page), 0.35), 0.9);
}
// A capsule: the way out at a point, and how far out it is.
vec3 tabField(vec2 p, vec2 h) {
  float r = min(h.x, h.y);
  vec2 v = p - clamp(p, r - h, h - r);
  float l = length(v);
  return vec3(l > 1e-4 ? v / l : vec2(0.0, -1.0), l - r);
}
vec2 tabUv(vec2 p) {
  return toUv(uCenter + vec2(uBodyX, 0.0) + p * uCssPx * uFaceCast.w);
}
vec3 tabSeen(vec2 p, vec2 h) {
  vec3 f = tabField(p, h);
  if (f.z >= 0.0) return backdrop(tabUv(p), 0.0);
  float within = -f.z;
  float size = 2.0 * min(h.x, h.y);
  float inner = min(60.0, 0.15 * size) * uTab.x * tabProfile(within, min(0.1 * size, 20.0) * uTab.x);
  float below = 9.0 * uTab.y * tabProfile(within + inner, 36.0);
  vec3 ground = backdrop(tabUv(p + f.xy * (below * uTab.x - inner)), 0.0);
  float material = 0.2 * size * uTab.x * tabProfile(within, 0.16 * size);
  float content = 17.5 * uTab.x * tabProfile(within + material, 11.2);
  vec4 label = textureLod(uFront, tabUv((p - f.xy * (material + content)) / max(uTab.z, 1e-3)), 0.0);
  // (On dark glass the ink takes some of the light behind it.)
  label.rgb = min(label.rgb + label.a * uTab.w * 0.62 * max(ground - 0.06, 0.0), vec3(label.a));
  return label.rgb + ground * (1.0 - label.a);
}
// What the lens shows at a point. (Its light, rim and shadow are the kit's own, or tabFace's.)
vec3 tabLens(vec2 p) {
  vec2 h = uHalf / (uCssPx * uFaceCast.w);
  float px = uDevicePx / (uCssPx * uFaceCast.w);
  vec3 f = tabField(p, h);
  vec2 n = f.xy;
  float depth = max(-f.z, 0.0);
  vec3 seen = tabSeen(p, h);
  // The colours part along the rim: seven images, each in its share of the spectrum.
  if (depth < 14.0) {
    vec2 way = mat2(-0.258819, 0.965926, 0.965926, 0.258819) * n * (2.0 * min(h.x, h.y) * uTab.x / 57.0);
    vec3 w1 = tabSeen(p + way, h);
    vec3 c1 = tabSeen(p - way, h);
    vec3 w2 = tabSeen(p + 2.0 * way, h);
    vec3 c2 = tabSeen(p - 2.0 * way, h);
    vec3 w3 = tabSeen(p + 3.0 * way, h);
    vec3 c3 = tabSeen(p - 3.0 * way, h);
    vec3 parted = vec3(
      (w1.r + 2.0 * w2.r + 3.0 * w3.r) / 6.0,
      (3.0 * seen.g + 2.0 * (w1.g + c1.g) + w2.g + c2.g) / 9.0,
      (c1.b + 2.0 * c2.b + 3.0 * c3.b) / 6.0);
    seen = mix(seen, parted, (1.0 - depth / 14.0) * smoothstep(0.0, px, depth) * uTab.x);
  }
  return seen;
}
// The lens over a bar with a frosted face: its light goes with the bar's. Outside it, a soft ring
// of shadow just past its lower edge, and a hairline round it.
vec4 tabFace(vec2 p) {
  vec2 h = uHalf / uCssPx;
  float px = uDevicePx / uCssPx;
  vec3 f = tabField(p, h);
  vec2 n = f.xy;
  float d = f.z;
  float cover = faceCover(d, px);
  float dark = 0.0;
  if (cover < 1.0) {
    float sigma = mix(1.0, 3.0, uTab.x);
    float drop = tabField(p - vec2(0.0, 8.0), h).z;
    dark = 0.1 * uTab.x * (faceEdge((drop + 4.0) / sigma) - faceEdge(drop / sigma));
    dark += min((1.45 + 0.6 * abs(n.y)) * faceHairline(backdrop(toUv(uCenter + vec2(uBodyX, 0.0) + p * uCssPx), 0.0), n, d, px, uFaceLight.zw), 0.95) * uTab.x * (1.0 - dark);
  }
  if (cover <= 0.0) return vec4(0.0, 0.0, 0.0, dark);
  vec3 seen = tabLens(p / uFaceCast.w);
  float depth = max(-d, 0.0);
  float weight = uTab.x * (1.0 - smoothstep(0.16, 0.4, depth / min(h.x, h.y)));
  if (weight > 0.0) {
    vec3 lit = faceFinish(seen, n, d, px, uFaceLight.xy, uFaceAim);
    lit *= 1.0 - min(faceLine(-d, px * 0.9, px) / max(cover, 1e-4), 1.0) * mix(0.16, 0.07 * (1.0 - abs(n.y)), uTab.w);
    seen = mix(seen, lit, weight);
  }
  return vec4(seen * cover, cover + dark * (1.0 - cover));
}
#endif
// Frosted glass: the backdrop under a gaussian blur of deviation sigma (design units),
// gathered from 32 taps on a golden-angle spiral out to 2.5 deviations. Each tap reads a
// mip about as wide as the gap between taps, so the frost stays smooth while the backdrop moves.
vec3 frosted(vec2 p, float sigma) {
  float lod = max(log2(sigma * 0.8 * uUnit) - 0.5, 0.0);
  vec3 sum = vec3(0.0);
  float total = 0.0;
  for (int i = 0; i < 32; i++) {
    float f = float(i) + 0.5;
    float r = sqrt(f / 32.0) * 2.5 * sigma;
    float a = f * 2.39996323;
    float w = exp(-0.5 * r * r / (sigma * sigma));
    sum += backdrop(toUv(p + r * vec2(cos(a), sin(a))), lod) * w;
    total += w;
  }
  return sum / total;
}
// The sharp bend: the backdrop at p pushed by bend, its colours split slightly.
vec3 bent(vec2 p, vec2 bend, float split, float lod) {
  return vec3(
    backdrop(toUv(p + bend * (1.0 + split)), lod).r,
    backdrop(toUv(p + bend), lod).g,
    backdrop(toUv(p + bend * (1.0 - split)), lod).b);
}
float roundRect(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
#ifdef FACE
// Corners that ease into the edges: a squircle at smoothing 0.8125, that of
// github.com/unzoid/liquid-glass (corners.glsl, MIT, notice in glass-surface.tsx), its fit as it
// stands. A corner of radius r keeps a circular arc in its middle and leaves it over a stretch that
// reaches (1 + s) r along each edge; a side too short for that eases in less (s). psi: the angle
// round the arc's centre from the edge's own axis. Returns rho / r and its slope.
vec2 squircleTurn(float s, float psi) {
  float from = 1.5707963 - 0.7853982 * s;
  if (s < 1e-3 || psi <= from) return vec2(1.0, 0.0);
  float span = 1.5707963 + atan(s) - from;
  float root = sqrt(1.0 + s * s);
  float m1 = s * root * span;
  float k1 = s * s * (-0.76417 + s * (0.00658 + s * (1.63745 - 0.77474 * s)));
  float k2 = s * s * (0.29963 + s * (-0.15395 + s * (0.60184 + 0.57503 * s)));
  float u = clamp((psi - from) / span, 0.0, 1.0);
  float v = 1.0 - u;
  float bump = u * u * v * v;
  float bumps = 2.0 * u * v * v - 2.0 * u * u * v;
  float at = 1.0 + u * u * ((3.0 - 2.0 * u) * (root - 1.0) + (u - 1.0) * m1) + k1 * bump + k2 * bump * u;
  float slope = u * (6.0 * v * (root - 1.0) + (3.0 * u - 2.0) * m1) + k1 * bumps + k2 * (bumps * u + bump);
  return vec2(at, slope / span);
}
float squircle(vec2 p, vec2 b, float r, float much) {
  r = min(r, min(b.x, b.y));
  vec2 q = abs(p) - b + r;
  float edge = max(q.x, q.y) - r;
  if (r < 1e-3) return edge;
  vec2 s = clamp(b / r - 1.0, 0.0, 0.8125 * much);
  float span = length(q);
  // The corner lies between the rays (1, -s.y) and (-s.x, 1).
  if (span < 1e-4 || q.y < -s.y * q.x || q.x < -s.x * q.y) return edge;
  float phi = atan(q.y, q.x);
  bool top = phi > 0.7853982;
  vec2 turn = squircleTurn(top ? s.x : s.y, top ? phi : 1.5707963 - phi);
  float slope = turn.y / turn.x;
  return max((span - r * turn.x) * inversesqrt(1.0 + slope * slope), edge);
}
#endif
// The body: a rounded box with a radius of its own in each corner. (The four distances agree
// where the quadrants meet: away from a corner, a rounded box does not depend on its radius.)
float bodyRect(vec2 p, vec4 r) {
#ifdef FACE
  if (uFaceMade.y > 0.0) return squircle(p, uHalf, p.x < 0.0 ? (p.y < 0.0 ? r.x : r.w) : (p.y < 0.0 ? r.y : r.z), uFaceMade.y);
#endif
  return roundRect(p, uHalf, p.x < 0.0 ? (p.y < 0.0 ? r.x : r.w) : (p.y < 0.0 ? r.y : r.z));
}
float melt(float a, float b, float k) {
  float h = clamp(0.5 + 0.5 * (a - b) / k, 0.0, 1.0);
  return mix(a, b, h) - k * h * (1.0 - h);
}
// The glass shape: a pill body, smoothly unioned with a separating droplet.
float bodyShape(vec2 p) {
  float body = bodyRect(p - vec2(uBodyX, 0.0), uCorners);
  if (uDrop.y > 0.0) {
    float d = length(p - vec2(uDrop.x, 0.0)) - uDrop.y;
    float k = max(uDrop.z, 1e-3);
    float h = clamp(0.5 + 0.5 * (d - body) / k, 0.0, 1.0);
    body = mix(d, body, h) - k * h * (1.0 - h);
  }
  // A row of droplets: each melts into the body and the droplets before it, so they leave as a chain.
  for (int i = 0; i < 4; i++) {
    if (float(i) >= uDropCount) break;
    body = melt(length(p - uDrops[i].xy) - uDrops[i].z, body, max(uDrops[i].w, 1e-3));
  }
  return body;
}
float blobRect(vec2 p) {
#ifdef FACE
  if (uFrameOn.y > 0.0) return squircle(p - uBlob.xy, uBlob.zw, uBlobShape.x, 1.0);
#endif
  return roundRect(p - uBlob.xy, uBlob.zw, uBlobShape.x);
}
// ...and with the optional second box (uBlobShape.y = its bridge softness, 0 = none).
float blobSoft(vec2 p) {
  float k = uBlobShape.y;
  if (uBlobNeck.y > 0.0) {
    float n = (p.x - uBlobNeck.x) / uBlobNeck.y;
    // A peaked falloff: as the softness drops, the bridge thins into a thread before it breaks.
    k *= exp(0.2 - sqrt(n * n + 0.04));
  }
  // On a small body the bridge belongs to the side that faces the second box: towards the far
  // edge the softness fades out (uBlobFade: how much, and how far in), or it raises a ridge there.
  if (uBlobFade.x > 0.0) {
    float back = smoothstep(-uHalf.y, -uHalf.y + 2.0 * uHalf.y * max(uBlobFade.y, 0.01), p.y * sign(uBlob.y));
    k *= mix(1.0, back, uBlobFade.x);
  }
  return max(k, 1e-3);
}
// The glass's own shape: the body, its droplet and its blob.
float selfShape(vec2 p) {
  float s = bodyShape(p);
  if (uBlobShape.y <= 0.0) return s;
  return melt(blobRect(p), s, blobSoft(p));
}
// A glass this one melts into (COHESION): a rounded box.
float nearBox(int i, vec2 p) {
  return roundRect(p - uNear[i].xy, uNear[i].zw, uNearShape[i].x);
}
// The shape: its own, melted into every glass within reach.
float shape(vec2 p) {
  float s = selfShape(p);
  for (int i = 0; i < 4; i++) {
    if (float(i) >= uNearCount) break;
    s = melt(nearBox(i, p), s, max(uNearShape[i].z, 1e-3));
  }
  return s;
}
// What casts the drop shadow: the body alone once a blob has a glass of its own.
float caster(vec2 p) {
  return uBlobShape.y > 0.0 && uBlobLine.z > 0.5 ? bodyShape(p) : shape(p);
}
// The body with corners at least as round as the bend is deep (see uBand in main).
float field(vec2 p) {
  float f = bodyRect(p - vec2(uBodyX, 0.0), uFieldCorners);
  if (uBlobShape.y > 0.0) f = melt(blobRect(p), f, blobSoft(p));
  for (int i = 0; i < 4; i++) {
    if (float(i) >= uNearCount) break;
    f = melt(roundRect(p - uNear[i].xy, uNear[i].zw, uNearShape[i].y), f, max(uNearShape[i].z, 1e-3));
  }
  return f;
}
// The reference darkens linear colour; on sRGB values the same factor is k^(1/2.2).
float dim(float k) { return pow(clamp(k, 0.0, 1.0), 1.0 / 2.2); }
vec3 dim(vec3 k) { return pow(clamp(k, 0.0, 1.0), vec3(1.0 / 2.2)); }
float height(vec2 p, float bevel) {
  float t = pow(clamp(-shape(p) / bevel, 0.0, 1.0), 1.0 / 1.4);
  return sqrt(1.0 - (1.0 - t) * (1.0 - t));
}
// Radial bend (the SVG card's): towards the centre, strongest at the rim, fading over the
// half size. uRadial is the full bend per axis (design units); uEdgeBand / 0.35 = bendDepth.
float radialRatio(float d) {
  return clamp(1.0 - abs(d) / (min(uHalf.x, uHalf.y) * uEdgeBand / 0.35), 0.0, 1.0);
}
// d = shape(q): the caller has it already.
vec2 radialBend(vec2 q, float d) {
  vec2 c = q - vec2(uBodyX, 0.0);
  float k = pow(radialRatio(d), uBendCurve) * smoothstep(1.5 * uCssPx, -0.5 * uCssPx, d);
  return -c / max(length(c), 1e-4) * k * uRadial;
}
// Frost after the bend: every tap is bent on its own, and taps outside the glass are left
// out (the SVG filter saw nothing beyond the card), so the rim keeps its colour.
vec3 frostedRadial(vec2 q, float dq, float sigma) {
  float lod = max(log2(sigma * 0.8 * uUnit) - 0.5, 0.0);
  vec3 sum = vec3(0.0);
  float total = 0.0;
  for (int i = 0; i < 32; i++) {
    float f = float(i) + 0.5;
    float r = sqrt(f / 32.0) * 2.5 * sigma;
    float a = f * 2.39996323;
    vec2 t = q + r * vec2(cos(a), sin(a));
    // One shape per tap: it masks the tap and bends it.
    float dt = shape(t);
    float w = exp(-0.5 * r * r / (sigma * sigma)) * step(dt, 0.0);
    sum += backdrop(toUv(uCenter + t + radialBend(t, dt)), lod) * w;
    total += w;
  }
  return total > 1e-4 ? sum / total : backdrop(toUv(uCenter + q + radialBend(q, dq)), lod);
}
// How much of the frost this deep in the glass is read from the picture (0 = worked out here).
// Within four of the picture's texels of the rim it is worked out in full: it changes too fast
// there for a smaller picture. The picture fades in over the inner half of that band.
float frostDeep(float d) {
  if (uFrostPass.x < 1.5) return 0.0;
  float band = 4.0 * uFrostPass.y * uDevicePx;
  return 1.0 - smoothstep(-band, -0.5 * band, d);
}
vec3 frostPicture() {
  return texture(uFrostPic, gl_FragCoord.xy * uFrostPass.zw).rgb;
}

#ifdef FACE
// The frost of a frosted face: as frosted, averaged as colour^gamma (uFaceBend.w).
vec3 faceFrost(vec2 p, float sigma) {
  float lod = max(log2(sigma * 0.8 * uUnit) - 0.5, 0.0);
  vec3 sum = vec3(0.0);
  float total = 0.0;
  for (int i = 0; i < 32; i++) {
    float f = float(i) + 0.5;
    float r = sqrt(f / 32.0) * 2.5 * sigma;
    float a = f * 2.39996323;
    float w = exp(-0.5 * r * r / (sigma * sigma));
    sum += pow(max(backdrop(toUv(p + r * vec2(cos(a), sin(a))), lod), vec3(0.0)), vec3(uFaceBend.w)) * w;
    total += w;
  }
  return pow(sum / total, vec3(1.0 / uFaceBend.w));
}
// A frosted face at a point (design units) d from the rim, n the way out there. frost: what lies behind,
// already bent and blurred. The tone, the colour around it caught by the rim, and the light.
vec3 faceGlass(vec3 frost, vec2 local, vec2 n, float d) {
  float px = uDevicePx / uCssPx;
  float dist = d / uCssPx;
  float within = max(-dist, 0.0);
  float halfMin = min(uHalf.x, uHalf.y) / uCssPx;
  float luma = faceLuma(frost);
  float most = max(max(frost.r, frost.g), frost.b);
  float chroma = most - min(min(frost.r, frost.g), frost.b);
  float saturation = uFace.w * (1.0 - 0.38 * smoothstep(0.12, 0.72, chroma));
  // (No lift: clear glass, which has no tone of its own.)
  vec3 seen = uFace.x > 0.0 ? clamp(vec3(uFace.x + luma * (uFace.y - uFace.z * luma)) + (frost - luma) * saturation, 0.0, 1.0) : frost;
  // The outermost point sees both sides of the edge.
  if (within < 1.0 && uFace.x > 0.0) {
    float outer = max(16.0, halfMin * 0.5) * tabProfile(within, max(16.0, halfMin * 0.4));
    seen = mix(seen, faceFrost(uCenter + local + n * outer * uCssPx, uFaceMore.y), 0.6 * (1.0 - within));
  }
  if (uFaceTint.a > 0.0) seen = mix(seen, clamp(uFaceTint.rgb * (0.75 + 0.5 * faceLuma(seen)), 0.0, 1.0), uFaceTint.a);
  vec3 lit = faceFinish(seen, n, dist, px, uFaceLight.xy, uFaceAim);
  // Colour brighter than what is under the rim, up to 60px off, spills onto it.
  bool crisp = uFaceMore.y <= 0.0;
  float reach = min(crisp ? 5.0 : 12.0, 0.6 * halfMin);
  if (within < reach && uFaceAim >= 0.0) {
    float wash = 1.0 - within / reach;
    vec2 edge = uCenter + local - n * d;
    vec2 ray = n * 60.0 * uCssPx;
    // (Read from the picture of the surroundings: the glass's own ends well before that.)
    float soft = uFaceMore.y * 1.6;
    vec3 nearby;
    if (crisp) {
      // Sharp glass: a narrow fan of points, so that one stroke counts for little.
      vec2 side = vec2(-ray.y, ray.x) * 0.1;
      nearby = 0.24 * around(edge + ray * 0.24 - side, 0.0) + 0.22 * around(edge + ray * 0.4 + side, 0.0) + 0.2 * around(edge + ray * 0.57, 0.0) + 0.18 * around(edge + ray * 0.76 - side, 0.0) + 0.16 * around(edge + ray * 0.98 + side, 0.0);
    } else {
      vec3 far = around(edge + ray, soft);
      nearby = max(0.42 * around(edge + ray * 0.33, soft) + 0.34 * around(edge + ray * 0.66, soft) + 0.24 * far, 0.62 * far);
    }
    float hue = max(max(nearby.r, nearby.g), nearby.b) - min(min(nearby.r, nearby.g), nearby.b);
    if (hue > 0.008) {
      vec3 delta = max(nearby - around(edge, soft), vec3(0.0));
      float peak = max(max(delta.r, delta.g), delta.b);
      if (peak > 0.0) {
        float bevel = faceLine(-dist, 1.2, px) / max(faceCover(dist, px), 1e-4);
        vec2 off = (local - n * d - vec2(uBodyX, 0.0)) / uHalf;
        float glint = 1.0 - smoothstep(0.0, 0.75, abs(dot(off, vec2(-n.y, n.x))));
        lit += (1.0 - lit) * delta * (crisp ? 0.55 : inversesqrt(0.05 + peak)) * smoothstep(0.008, 0.075, hue) * (0.3 * wash * wash + (0.66 + 0.2 * glint) * bevel);
      }
    }
  }
  return lit;
}
#endif
void main() {
  // The frost's own pass draws one texel for every uFrostPass.y pixels each way, and a little
  // past the rim, so that a pixel on the rim finds its neighbours in the picture.
  bool pre = uFrostPass.x > 0.5 && uFrostPass.x < 1.5;
  vec2 fc = pre ? gl_FragCoord.xy * uFrostPass.y : gl_FragCoord.xy;
  float frostReach = pre ? 1.0 + 2.0 * uFrostPass.y * uDevicePx : 1.0;
  vec2 px = vec2(fc.x, uSize.y - fc.y);
  vec2 local = px / uUnit - uCenter;
  float dist = shape(local);
#ifdef FACE
  bool faced = uFaceBend.x > 0.0;
  // Laid over the lens's own glass: that one is drawn too, and has the frost's own pass to itself.
  bool blends = faced && uFaceMore.x < 1.0;
  if (faced && uTab.x > 0.0) {
    outColor = pre ? vec4(0.0) : tabFace((local - vec2(uBodyX, 0.0)) / uCssPx);
    return;
  }
#endif

  // Melted into other glass (COHESION), both canvases draw one body: each its own side of the line
  // where the two glasses are as near (side: how much nearer the nearest neighbour is here). What
  // the look depends on is shared across the bridge: a neighbour takes r / (1 + \u03A3 r) of it, none
  // deep in this glass, half on that line, all of it deep in its own glass. Both canvases work out
  // the same values on the line, so it does not show. Without neighbours, each is this glass's own.
  float side = -1.0;
  float share = 1.0;
  float mine = dist;
  float nearTotal = 1.0;
  float nearT[4] = float[4](0.0, 0.0, 0.0, 0.0);
  float nearD[4] = float[4](0.0, 0.0, 0.0, 0.0);
  float scale = 1.0;
  float bevel = uBevel;
  float refract = uRefract;
  float blurShift = uBlurShift;
  float shadowAmount = uShadow;
  float shadowSoft = uShadowSoft;
  float shadowOffset = uShadowOffset;
  float ny = local.y / uHalf.y;
  float nx = (local.x - uBodyX) / uHalf.x;
  float ly = local.y;
  vec2 lightDir = uLightDir;
  vec3 lineColor = uBorder;
  float lineAlpha = step(1e-4, uBorderWidth) * uBorderAlpha;
  float lineWidth = uBorderWidth;
  vec3 mirrorShape = vec3(uMirror.z, uReach, uSoft);
  float glowNear = 0.0;
  float lightNear = 0.0;
  float ownLight = 1.0;
  if (uNearCount > 0.0) {
    mine = selfShape(local);
    float nearest = 1e9;
    float sumScale = 1.0;
    float sumBevel = uBevel;
    float sumRefract = uRefract;
    vec3 sumShadow = vec3(uShadow, uShadowSoft, uShadowOffset);
    vec3 sumPlace = vec3(ny, nx, ly);
    vec2 sumDir = uLightDir;
    vec3 sumLine = uBorder * lineAlpha;
    float sumAlpha = lineAlpha;
    float sumWidth = uBorderWidth * lineAlpha;
    vec3 sumMirror = mirrorShape;
    float apartAll = 0.0;
    float glowJoined = 0.0;
    float lightJoined = 0.0;
    for (int i = 0; i < 4; i++) {
      if (float(i) >= uNearCount) break;
      float d = nearBox(i, local);
      nearD[i] = d;
      nearest = min(nearest, d);
      // How far this point has gone over to the neighbour: 0 to 1 across the bridge's softness.
      float t = clamp(0.5 + (mine - d) / max(uNearShape[i].z, 1e-3), 0.0, 1.0);
      nearT[i] = t;
      float r = t / max(1.0 - t, 1e-4);
      nearTotal += r;
      vec4 n = uNear[i];
      sumScale += r * uNearShade[i].w;
      sumBevel += r * uNearShape[i].w;
      sumRefract += r * uNearLook[i].x;
      sumShadow += r * uNearShade[i].xyz;
      sumPlace += r * vec3((local.y - n.y) / n.w, (local.x - n.x) / n.z, local.y - n.y);
      sumDir += r * vec2(cos(uNearLook[i].w), sin(uNearLook[i].w));
      float a = uNearLine[i].w;
      sumLine += r * a * uNearLine[i].rgb;
      sumAlpha += r * a;
      sumWidth += r * a * uNearLook[i].z;
      sumMirror += r * uNearMirror[i].xyz;
      // The light of a press on either glass: shared like the rest while they are apart, and all of
      // it everywhere once they are joined, so it runs on through the whole body.
      // ...fading as it goes deeper into this glass from the line between them, as a reflection would.
      float join = uNearPair[i].y * exp(-max(d - mine, 0.0) / max(uHalf.y * uNearFade, 0.5));
      float apart = r * (1.0 - join);
      apartAll += apart;
      vec2 gd = (local - uNearGlow[i].xy) / max(uNearGlow[i].z, 1.0);
      float glow = uNearGlow[i].w * exp(-dot(gd, gd));
      float light = uNearLight[i].w * max(1.0 - length(local - uNearLight[i].xy) / max(uNearLight[i].z, 1e-3), 0.0);
      glowNear += apart * glow;
      lightNear += apart * light;
      glowJoined += join * glow;
      lightJoined += join * light;
    }
    side = mine - nearest;
    share = clamp(0.5 - side / (4.0 * uDevicePx), 0.0, 1.0);
    // Lengths built into the look (in design units) follow the shared design unit.
    scale = sumScale / nearTotal;
    bevel = sumBevel / nearTotal;
    refract = sumRefract / nearTotal;
    blurShift = uBlurShift + log2(max(scale, 1e-3));
    shadowAmount = sumShadow.x / nearTotal;
    shadowSoft = sumShadow.y / nearTotal;
    shadowOffset = sumShadow.z / nearTotal;
    ny = sumPlace.x / nearTotal;
    nx = sumPlace.y / nearTotal;
    ly = sumPlace.z / nearTotal;
    if (dot(sumDir, sumDir) > 1e-6) lightDir = normalize(sumDir);
    lineAlpha = sumAlpha / nearTotal;
    if (sumAlpha > 1e-4) {
      lineColor = sumLine / sumAlpha;
      lineWidth = sumWidth / sumAlpha;
    }
    mirrorShape = sumMirror / nearTotal;
    glowNear = glowNear / nearTotal + glowJoined;
    lightNear = lightNear / nearTotal + lightJoined;
    ownLight = 1.0 - apartAll / nearTotal;
  }

  // Drop shadow: tight + ambient, kept near the glass, faded before the canvas edge.
  float vFade = smoothstep(-0.1, 0.9, ny) * 0.92 + 0.08;
  // (uShadowFlush: the shadow is whole from the edge on, with no lighter band between it and the glass.)
  float outside = mix(smoothstep(-4.0 * scale, 14.0 * scale, dist), 1.0, uShadowFlush);
  float near = 1.0 - smoothstep(-6.0 * scale, shadowSoft, caster(local - vec2(0.0, shadowOffset)));
  float far = 1.0 - smoothstep(-10.0 * scale, shadowSoft * 1.5, caster(local - vec2(0.0, shadowOffset * 1.6)));
  // (uRoom: what the canvas keeps at its sides and top for the glass alone. The shadow ends before it.)
  float border = min(min(px.x - uRoom.x, px.y - uRoom.y), min(uSize.x - px.x - uRoom.x, uSize.y - px.y));
  float sh = clamp((near + far) * shadowAmount * vFade * outside, 0.0, 0.85) * smoothstep(0.0, 14.0, border);
  // One glass over the other, the upper one's shadow falls across the line between the two, onto
  // the lower one's side, and the shared place (ny) there says "above my middle: no shadow": the
  // shadow would stop at the line. So stacked glasses each cast their own shadow whole, on both
  // sides of the line, as two that have not melted do (see share below). stacked: 0 for glasses
  // side by side, where nothing of this is done, to 1 for one right over the other.
  float stacked = 0.0;
  if (uNearCount > 0.0) {
    for (int i = 0; i < 4; i++) {
      if (float(i) >= uNearCount) break;
      vec4 n = uNear[i];
      float gapX = abs(n.x - uBodyX) - uHalf.x - n.z;
      float gapY = abs(n.y) - uHalf.y - n.w;
      stacked = max(stacked, smoothstep(0.0, 1.0, (gapY - gapX) / max(min(uHalf.y, n.w), 1e-3)));
    }
    if (stacked > 0.0) {
      bool alone = uBlobShape.y > 0.0 && uBlobLine.z > 0.5;
      vec2 nearAt = local - vec2(0.0, uShadowOffset);
      vec2 farAt = local - vec2(0.0, uShadowOffset * 1.6);
      float ownNear = 1.0 - smoothstep(-6.0, uShadowSoft, alone ? bodyShape(nearAt) : selfShape(nearAt));
      float ownFar = 1.0 - smoothstep(-10.0, uShadowSoft * 1.5, alone ? bodyShape(farAt) : selfShape(farAt));
      float ownFade = smoothstep(-0.1, 0.9, local.y / uHalf.y) * 0.92 + 0.08;
      float ownOutside = mix(smoothstep(-4.0, 14.0, mine), 1.0, uShadowFlush);
      float own = clamp((ownNear + ownFar) * uShadow * ownFade * ownOutside, 0.0, 0.85) * smoothstep(0.0, 14.0, border);
      sh = mix(sh, own, stacked);
    }
  }
  vec4 outsideCol = vec4(0.0, 0.0, 0.0, 1.0 - dim(1.0 - sh));
#ifdef FACE
  if (faced) {
    float shade = uFaceCast.z * (1.0 - faceEdge(caster(local - vec2(0.0, uFaceCast.x * uCssPx)) / (uFaceCast.y * uCssPx)));
    float d = dist / uCssPx;
    if (d < 2.5) {
      float e = 0.5 * uCssPx;
      vec2 n = normalize(vec2(shape(local + vec2(e, 0.0)) - dist, shape(local + vec2(0.0, e)) - dist) + 1e-6);
      shade += (1.0 - shade) * faceHairline(backdrop(toUv(uCenter + local), 0.0), n, d, uDevicePx / uCssPx, uFaceLight.zw);
    }
    outsideCol = mix(outsideCol, vec4(0.0, 0.0, 0.0, shade), uFaceMore.x);
  }
  // Where the frame of a Card goes: all of the shape, or what came out of the body.
  float frameHere = uFrameOn.y > 0.0 ? max(uFrameOn.x, uBlobShape.y > 0.0 ? smoothstep(-2.0, 8.0, bodyRect(local - vec2(uBodyX, 0.0), uCorners)) : 0.0) : 0.0;
  vec2 frameOut = vec2(0.0, -1.0);
  if (frameHere > 0.0 && dist > -18.0 * uCssPx && dist < 2.5 * uCssPx) {
    float e = 0.5 * uCssPx;
    frameOut = normalize(vec2(shape(local + vec2(e, 0.0)) - shape(local - vec2(e, 0.0)), shape(local + vec2(0.0, e)) - shape(local - vec2(0.0, e))) + 1e-6);
    float line = frameHere * faceHairline(backdrop(toUv(uCenter + local), 0.0), frameOut, dist / uCssPx, uDevicePx / uCssPx, uFrame.zw);
    outsideCol = vec4(0.0, 0.0, 0.0, line) + outsideCol * (1.0 - line);
  }
#endif

  // Glow (see below): its strength here. It stays inside the glass unless a halo is asked for
  // (uGlowHalo: 1 = around the body, 2 = around the blob; and how much).
  float glowAt = 0.0;
  if (uGlow.w > 0.0) {
    vec2 gd = (local - uGlow.xy) / max(uGlow.z, 1.0);
    glowAt = uGlow.w * exp(-dot(gd, gd));
    if (uGlowHalo.x > 0.5) {
      // Past that edge it brightens the page the same way: the page's own colour at its
      // brightest, laid over just thick enough to lift the surface colour to L^(1 / (1 + halo)).
      float edgeDist = uGlowHalo.x > 1.5 ? roundRect(local - uBlob.xy, uBlob.zw, uBlobShape.x) : bodyRect(local - vec2(uBodyX, 0.0), uCorners);
      float halo = glowAt * uGlowHalo.y * exp(-max(edgeDist, 0.0) / 28.0) * smoothstep(0.0, 14.0, border);
      float pageL = max(dot(uSurface, vec3(0.2126, 0.7152, 0.0722)), 1e-4);
      float pageMax = max(max(uSurface.r, uSurface.g), uSurface.b);
      float cover = clamp((pow(pageL, 1.0 / (1.0 + halo)) / pageL - 1.0) * pageMax / max(1.0 - pageMax, 1e-3), 0.0, 1.0);
      outsideCol = vec4(uSurface / max(pageMax, 1e-3) * cover, cover + outsideCol.a * (1.0 - cover));
    }
  }

  // Outside the glass the shadow (and the halo) is the whole pixel: about half of every canvas
  // stops here, before the bevel, the bend and the light are worked out.
  float aa = max(fwidth(dist), 1e-4);
#ifdef FACE
  if (faced && !blends) aa = 0.8 * uDevicePx;
#endif
  float mask = 1.0 - smoothstep(-aa, aa, dist);
  // Past the line, the neighbour's own canvas draws the body: here only this glass's share of the
  // shadow the two cast together. Along the line the two canvases cross-fade over a few px: the
  // one beneath draws its glass a little past the line, and the one above fades in over it, so
  // what little the two pictures differ by (each blurs its own picture of the page) does not show
  // as a line. cover: how much of the glass this canvas draws here.
  float cover = 1.0;
  if (uNearCount > 0.0) {
    // (Stacked, each casts its own shadow on both sides: see stacked above.)
    outsideCol *= stacked > 0.0 ? mix(share, 1.0, stacked) : share;
    float fade = 4.0 * uCssPx;
    for (int i = 0; i < 4; i++) {
      if (float(i) >= uNearCount) break;
      float s = mine - nearD[i];
      if (uNearPair[i].x > 0.5) cover *= step(s, fade + 2.0 * uDevicePx);
      else cover *= smoothstep(fade, -fade, s);
    }
    if (cover <= 0.0 && !pre) {
      outColor = outsideCol * (1.0 - mask);
      return;
    }
  }
  if (mask <= 0.0 && !pre) {
    outColor = outsideCol;
    return;
  }

#ifdef FACE
  vec3 faceBody = vec3(0.0);
  float faceShare = blends ? uFaceMore.x * (uBlobShape.y > 0.0 ? 1.0 - smoothstep(-2.0, uFaceMore.z, bodyRect(local - vec2(uBodyX, 0.0), uCorners)) : 1.0) : 1.0;
  if (faced && faceShare > 0.0 && !(pre && blends)) {
    float e = 0.5 * uCssPx;
    vec2 n = normalize(vec2(shape(local + vec2(e, 0.0)) - shape(local - vec2(e, 0.0)), shape(local + vec2(0.0, e)) - shape(local - vec2(0.0, e))) + 1e-6);
    float halfMin = min(uHalf.x, uHalf.y);
    float pull = halfMin * uFaceBend.y * tabProfile(max(-dist, 0.0), clamp(uFaceBend.x * uCssPx, uCssPx, halfMin));
    float deep = pre || blends ? 0.0 : frostDeep(dist);
    vec3 frost = deep > 0.0 ? frostPicture() : vec3(0.0);
    if (deep < 1.0) {
      vec2 at = uCenter + local;
      vec3 here = uFaceMore.y > 0.0 ? faceFrost(at - n * pull, uFaceMore.y) : backdrop(toUv(at - n * pull), 0.0);
      float parted = uFaceMade.x * pull / max(halfMin * uFaceBend.y, 1e-3);
      if (parted > 0.001) {
        vec2 red = at - n * pull * (1.0 - parted);
        vec2 blue = at - n * pull * (1.0 + parted);
        here.r = uFaceMore.y > 0.0 ? faceFrost(red, uFaceMore.y).r : backdrop(toUv(red), 0.0).r;
        here.b = uFaceMore.y > 0.0 ? faceFrost(blue, uFaceMore.y).b : backdrop(toUv(blue), 0.0).b;
      }
      frost = mix(here, frost, deep);
    }
    if (pre) {
      outColor = vec4(frost, 1.0);
      return;
    }
    vec3 face = faceGlass(frost * (1.0 - uFaceBend.z), local, n, dist);
    faceBody = face;
    if (uFaceAim >= 0.0) {
      // The light of a press is the kit's own (GLOW, LIGHT).
      float glow = glowAt;
      if (uNearCount > 0.0) glow = glow * ownLight + glowNear;
      float faceL = max(faceLuma(face), 1e-4);
      face *= pow(faceL, 1.0 / (1.0 + glow)) / faceL;
      float white = uLight.w > 0.0 ? uLight.w * max(1.0 - length(local - uLight.xy) / max(uLight.z, 1e-3), 0.0) : 0.0;
      if (uNearCount > 0.0) white = white * ownLight + lightNear;
      face = mix(face, vec3(1.0), min(white, 1.0));
      if (!blends) {
        outColor = mix(outsideCol, vec4(clamp(face, 0.0, 1.0), 1.0), mask * cover);
        return;
      }
      faceBody = face;
    }
  }
#endif

  // The lighting belongs to the body. A melted blob takes none of it (no reflection, inner
  // shading, rim light or caustic): its face stays flat, and the light fades out where it begins.
  float lit = 1.0;
  if (uBlobShape.y > 0.0) lit = 1.0 - smoothstep(-2.0, 8.0, bodyRect(local - vec2(uBodyX, 0.0), uCorners));
  // A blob with a glass of its own: its tint, frost and bend take over where the light leaves.
  float own = (1.0 - lit) * uBlobLine.z;
  float frostCover = mix(uFrost, uBlobMat.x, own);
  float frostBlur = mix(uFrostBlur, uBlobMat.y, own);
  float bendCurve = mix(uBendCurve, uBlobMat.z, own);
  float edgeBand = mix(uEdgeBand, uBlobMat.w, own);

  // Surface normal from the bevel height field.
  float e = 1.25 * scale;
  float h = height(local, bevel);
  vec2 grad = vec2(height(local + vec2(e, 0.0), bevel) - h, height(local + vec2(0.0, e), bevel) - h) / e;
  vec3 normal = normalize(vec3(-grad * 42.0 * scale, 1.0));
  float depth = clamp(1.0 - h, 0.0, 1.0);
  float edge = 1.0 - smoothstep(0.0, bevel * edgeBand, -dist);
  vec2 dir = normalize(vec2(shape(local + vec2(e, 0.0)) - dist, shape(local + vec2(0.0, e)) - dist) + 1e-6);

  vec3 glass;
#ifdef FACE
  if (faced && !blends) {
    // Under the kit's own light: everything below is what liquid glass gets.
    glass = faceBody;
  } else if (uTab.x > 0.0) {
    glass = tabLens((local - vec2(uBodyX, 0.0)) / (uCssPx * uFaceCast.w));
  } else
#endif
  if (uTextured > 0.5 && uBezel.x > 0.0) {
    // Bezel bend (Glisse's optics, MIT). uBezel: the bevel's width, the pull at the very edge
    // (design units), the zoom, and how far apart the colours are read along the pull.
    // The way in from the rim turns smoothly round each corner: that of a shape whose corners
    // are at least as round as the bevel is wide (the field; see uFieldRadius).
    float fd = field(local);
    vec2 way = normalize(vec2(field(local + vec2(e, 0.0)) - fd, field(local + vec2(0.0, e)) - fd) + 1e-6);
    float x = clamp(-dist / uBezel.x, 0.0, 1.0);
    float pull = uBezel.y * (1.0 - sqrt((2.0 - x) * x));
    vec2 middle = uCenter + vec2(uBodyX, 0.0);
    vec2 base = middle + (local - vec2(uBodyX, 0.0)) / uBezel.z - way * pull;
    vec2 spread = way * pull * uBezel.w;
    // (Read apart by under a fifth of a device px, the colours are one reading.)
    bool split = dot(spread, spread) * uUnit * uUnit >= 0.04;
    if (frostBlur > 0.0 && dist < frostReach) {
      // Frosted: each colour gathers its own patch, where the weight of its readings lies.
      // (Deep in large glass it is read from the frost's own picture, as on every other bend.)
      float deep = frostDeep(dist);
      vec3 frost = deep > 0.0 ? frostPicture() : vec3(0.0);
      if (deep < 1.0) {
        vec3 here = split
          ? vec3(frosted(base + spread * 0.7778, frostBlur).r, frosted(base, frostBlur).g, frosted(base - spread * 0.7778, frostBlur).b)
          : frosted(base, frostBlur);
        frost = mix(here, frost, deep);
      }
      if (pre) {
        outColor = vec4(frost, 1.0);
        return;
      }
      glass = frost;
    } else if (split) {
      // Seven readings along the bend: red weighted to the far end, blue to the near, green
      // between, each as soft as the readings are apart, so the colours run into each other.
      float wide = max(log2(max(length(spread) * uUnit / 3.0, 1.0)), 0.0);
      vec3 a = backdrop(toUv(base + spread), wide);
      vec3 b = backdrop(toUv(base + spread * 0.6667), wide);
      vec3 c = backdrop(toUv(base + spread * 0.3333), wide);
      vec3 d = backdrop(toUv(base), wide);
      vec3 f = backdrop(toUv(base - spread * 0.3333), wide);
      vec3 g = backdrop(toUv(base - spread * 0.6667), wide);
      vec3 k = backdrop(toUv(base - spread), wide);
      glass = vec3(
        (a.r + b.r * 0.6667 + c.r * 0.3333) * 0.5,
        (b.g * 0.3333 + c.g * 0.6667 + d.g + f.g * 0.6667 + g.g * 0.3333) / 3.0,
        (f.b * 0.3333 + g.b * 0.6667 + k.b) * 0.5);
    } else {
      glass = backdrop(toUv(base), 0.0);
    }
    if (uSaturation != 1.0) glass = max(mix(vec3(dot(glass, vec3(0.2126, 0.7152, 0.0722))), glass, uSaturation), 0.0);
  } else if (uTextured > 0.5 && (uRadial.x > 0.0 || uRadial.y > 0.0)) {
    // Radial bend, then frost: the old SVG card's rim.
    float ratio = radialRatio(dist);
    float sharpLod = max(uBlurShift, 0.0);
    if (uFrostBlur > 0.0 && dist < frostReach) {
      float deep = frostDeep(dist);
      vec3 frost = deep > 0.0 ? frostPicture() : vec3(0.0);
      if (deep < 1.0) frost = mix(frostedRadial(local, dist, uFrostBlur * mix(1.0, uFrostEdge, pow(ratio, 1.3))), frost, deep);
      if (pre) {
        outColor = vec4(frost, 1.0);
        return;
      }
      glass = uFrostMix < 1.0 ? mix(bent(uCenter + local, radialBend(local, dist), uDisp * 0.35, sharpLod), frost, uFrostMix) : frost;
    } else {
      glass = bent(uCenter + local, radialBend(local, dist), uDisp * 0.35, sharpLod);
    }
    if (uSaturation != 1.0) glass = max(mix(vec3(dot(glass, vec3(0.2126, 0.7152, 0.0722))), glass, uSaturation), 0.0);
  } else if (uTextured > 0.5) {
    // Refraction: magnify the middle, bend inwards at the rim, split colours slightly.
    // A lens with square corners (uBand > 0) bends deeper than its corner radius. The
    // bend then follows a shape whose corners are at least that round: on the real
    // shape its direction would break along the diagonals. Mask and light keep the real shape.
    float bendEdge = edge;
    vec2 bendDir = dir;
    if (uBand > 0.0) {
      float fd = field(local);
      bendDir = normalize(vec2(field(local + vec2(e, 0.0)) - fd, field(local + vec2(0.0, e)) - fd) + 1e-6);
      bendEdge = 1.0 - smoothstep(0.0, uBand, -fd);
    }
    vec2 magnified = local / (uMag * h + 1.0);
    vec2 bend = -bendDir * refract * pow(bendEdge, bendCurve);
    float split = uDisp * 0.35 * (1.0 - own);
    float lod = max(mix(uBlurCenter, uBlurEdge, pow(bendEdge, 1.3)) + blurShift, 0.0);
    vec2 at = uCenter + magnified;
    if (frostBlur > 0.0 && dist < frostReach) {
      // Frosted (inside the glass only: outside, nothing of it shows). The frost hides the
      // colour split, so one bent point is enough; uFrostMix lets the sharp bend show through.
      float deep = frostDeep(dist);
      vec3 frost = deep > 0.0 ? frostPicture() : vec3(0.0);
      if (deep < 1.0) frost = mix(frosted(at + bend, frostBlur * mix(1.0, uFrostEdge, pow(bendEdge, 1.3))), frost, deep);
      if (pre) {
        outColor = vec4(frost, 1.0);
        return;
      }
      glass = uFrostMix < 1.0 ? mix(bent(at, bend, split, lod), frost, uFrostMix) : frost;
    } else {
      glass = bent(at, bend, split, lod);
    }
    // Vibrancy: what shows through, more (or less) saturated; a blob's own glass has its own.
    float vivid = mix(uSaturation, uBlobLook.w, own);
    if (vivid != 1.0) glass = max(mix(vec3(dot(glass, vec3(0.2126, 0.7152, 0.0722))), glass, vivid), 0.0);
  } else {
    // Tinted glass: its own colour in the middle, thinning towards the rim.
    glass = mix(uSurface, uColor, 1.0 - edge * uEdgeClear);
  }

  // (The frost's own pass ends here: where there is no frost, its picture is empty.)
  if (pre) {
    outColor = vec4(0.0);
    return;
  }

  // Top reflection.
  float top = ((1.0 - smoothstep(-0.05, 0.75, ny)) * (1.0 - nx * 0.12) * uTopRefl * 0.6 + uTopBase) * lit;
  vec3 topDim = dim(1.0 - vec3(1.0, 1.0, 0.72) * top);
  glass *= topDim;
  vec3 seenThrough = glass;

  // Frosted resting state: a still lens is the flat highlight colour.
  glass = mix(glass, mix(uColor, uBlobLook.rgb, own), frostCover * step(0.5, uTextured));
#ifdef FACE
  if (blends && uFaceAim < 0.0) glass = mix(glass, faceBody, faceShare);
#endif
  // Melted into a neighbour (COHESION), the glass turns into that one's tint or colour across the
  // bridge. Clear glass beside tinted turns all the way by the line, for the tinted side cannot
  // draw what lies behind: that one keeps its own look, and the clear side meets it there.
  float mirrorShare = 1.0;
  if (uNearCount > 0.0) {
    vec3 sumLook = glass;
    float sumW = 1.0;
    float sumMirrors = 1.0;
    for (int i = 0; i < 4; i++) {
      if (float(i) >= uNearCount) break;
      bool clearNear = uNearLook[i].y > 0.5;
      float t = clearNear == (uTextured > 0.5) ? nearT[i] : (clearNear ? 0.0 : min(1.0, 2.0 * nearT[i]));
      float w = t / max(1.0 - t, 1e-4);
      vec3 look = clearNear ? mix(seenThrough, uNearTint[i].rgb, uNearTint[i].a) : mix(uSurface, uNearTint[i].rgb, 1.0 - edge * uEdgeClear) * topDim;
      sumLook += w * look;
      sumW += w;
      sumMirrors += w * uNearMirror[i].w;
    }
    glass = sumLook / sumW;
    // What it mirrors is shared the same way: towards tinted glass, which mirrors nothing, it fades
    // out. Each canvas mirrors its own picture of the surroundings, so the mirror fades out across
    // the bridge too, to nothing on the line: the middle of one body mirrors nothing anyway.
    mirrorShare = sumMirrors / sumW;
    for (int i = 0; i < 4; i++) {
      if (float(i) >= uNearCount) break;
      mirrorShare *= 1.0 - 4.0 * nearT[i] * (1.0 - nearT[i]);
    }
  }

  // Inner shading: just inside the rim, a wide band on the left, a deep ring.
  float up = clamp(-dir.y, 0.0, 1.0);
  float right = clamp(dir.x, 0.0, 1.0);
  float left = clamp(-dir.x, 0.0, 1.0);
  float down = clamp(dir.y, 0.0, 1.0);
  float inner = uInner * lit;
  float innerBand = smoothstep(bevel * -0.19, bevel * -0.024, dist);
  glass *= dim(1.0 - innerBand * (up + left * 0.6 + right * 0.3 + down * 0.15) * inner * 2.2);
  float deepBand = smoothstep(bevel * -0.73, bevel * -0.13, dist);
  glass *= dim(1.0 - deepBand * left * inner * 2.0);
  float hx = (dist + bevel * 0.45) / (bevel * 0.26);
  float ring = exp(-hx * hx);
  glass *= dim(1.0 - ring * (right * 0.9 + up * 0.5 + left * 0.4 + down * 0.3) * inner * 1.5);

  // Rim light + fresnel; leans a little towards the cursor when there is one.
  float fresnel = pow(clamp(1.0 - normal.z, 0.0, 1.0), 6.0);
  float rimW = max(uDevicePx * 1.1, scale) * uRimWidth;
  float rimLine = 1.0 - smoothstep(0.0, rimW * 1.6, abs(dist + rimW * 1.8));
  float fall = exp(-(ly / (30.0 * scale)) * (ly / (30.0 * scale)));
  float studio = right * right * fall * 0.9 + down * down * 0.2 + left * left * 0.55;
  float lightCos = dot(dir, lightDir);
  float facing = clamp(lightCos, 0.0, 1.0);
  float away = clamp(-lightCos, 0.0, 1.0);
  float aimed = facing * facing * 0.9 + away * away * 0.55;
  float lean = uLightMix * 0.4;
  float rimDir = mix(studio, aimed, lean);
  float front = mix(right, facing, lean);
  float back = mix(left, away, lean);
  // What this point of the glass mirrors. The bevel is a curved mirror: its very edge looks far
  // out, the way the rim faces there, and the look shortens with depth, down to nothing at the
  // band's inner end (uMirror.z). So a neighbour's picture is squeezed into the rim, deepest
  // where it is nearest and thinner as the rim turns away from it: a crescent on a round glass,
  // on a pill a band that tapers round the ends. Each point gathers a soft patch of the
  // surroundings (uSoft wide) at three places along its look, so the picture has no hard edge.
  // What the glass lies on is gathered the same way on the rim's inner side, as far in as the
  // look goes out (no further than the glass's shorter half): the mirror shows what differs from
  // that, so a picture the glass lies on is not taken for a neighbour. It counts once it differs
  // from the page's surface by more than a neighbour's colour can reach in through those soft
  // patches (uUnder: from where, and where in full): on a plain page it is the surface itself.
  float into = clamp(-dist / mirrorShape.x, 0.0, 1.0);
  float look = mirrorShape.y * (1.0 - into);
  vec2 rimAt = uCenter + local - dir * dist;
  vec2 across = vec2(-dir.y, dir.x) * mirrorShape.z * 0.7;
  bool mirrors = uMirror.x + uMirror.y > 0.0 && into < 1.0;
  float inside = min(uHalf.x, uHalf.y);
  vec3 seen = vec3(0.0);
  vec3 under = mirrors ? vec3(0.0) : uSurface;
  for (int i = 0; i < 3; i++) {
    float ahead = look * (0.4 + 0.3 * float(i));
    vec2 at = rimAt + dir * ahead;
    seen += (around(at, mirrorShape.z) * 0.4 + around(at + across, mirrorShape.z) * 0.3 + around(at - across, mirrorShape.z) * 0.3) * uSeen[i];
    if (mirrors) {
      vec2 below = rimAt - dir * min(ahead, inside);
      under += (around(below, mirrorShape.z) * 0.4 + around(below + across, mirrorShape.z) * 0.3 + around(below - across, mirrorShape.z) * 0.3) * uSeen[i];
    }
  }
  vec3 lies = abs(under - uSurface);
  under = mix(uSurface, under, smoothstep(uUnder.x, uUnder.y, max(max(lies.r, lies.g), lies.b)));
  // The light is white where it lands; the far side and the bottom are lit by what bounces back
  // from the surroundings, and take their colour (white from anything dark or grey).
  float seenMax = max(max(seen.r, seen.g), seen.b);
  vec3 bounce = mix(vec3(1.0), seen / max(seenMax, 1e-3), smoothstep(0.08, 0.5, seenMax) * uBounce.y);
  vec3 rimCol = mix(vec3(1.0), bounce, down * 0.6);
  rimCol = mix(rimCol, bounce * uBounce.x, back * 0.85);
  glass += rimCol * (rimLine * rimDir * uRim + fresnel * front * uFresnel * step(0.001, uRim)) * lit;

  // Reflection: the rim mirrors what differs from what the glass lies on (the page's surface, or
  // the picture under it). A neighbour of another colour shows on the rim that faces it; a darker
  // one dims it a little. What lies under the glass itself shows through it and is mirrored
  // nowhere: the tint covers the glass to its edge.
  // (uMirror: on the line, in the band inside it, that band's depth, the dimming. uSeen.w: the gain.)
  // much: how far what is seen differs from what is under; hue: that difference at full strength.
  vec3 differs = (seen - under) * uSeen.w;
  float much = max(max(abs(differs.r), abs(differs.g)), abs(differs.b));
  vec3 hue = differs / max(much, 1e-4);
  much = min(much, 1.0);
  // On the rim it is the rim light's own line, no thicker; the band begins inside that line.
  float band = pow(1.0 - into, uFall) * uMirror.y * smoothstep(0.0, rimW * 1.8, -dist);
  float mirror = min(lit * max(rimLine * uMirror.x, band), 1.0) * much * mirrorShare;
  // What it lacks of the colour under the glass is taken out of the glass; then the glass is
  // lifted towards the neighbour's colour: dark glass mirrors it on any page.
  glass *= 1.0 - max(-hue, 0.0) * mirror * uMirror.w;
  glass += max(clamp(under + hue, 0.0, 1.0) - glass, 0.0) * mirror;

  // Glow: light let in at one point, fading smoothly with distance. It brightens whatever glass
  // is near, evenly from the middle to the rim, a melted blob included (the halo is above),
  // unless the light is kept to the body (uGlowBlob: how much of it the blob takes).
  // Melted, the light of a press on a neighbour runs on into this side of the bridge.
  float glassL = max(dot(glass, vec3(0.2126, 0.7152, 0.0722)), 1e-4);
  float glowHere = glowAt * mix(uGlowBlob, 1.0, lit);
  if (uNearCount > 0.0) glowHere = glowHere * ownLight + glowNear;
  glass *= pow(glassL, 1.0 / (1.0 + glowHere)) / glassL;

  // Pointer light (LIGHT): white laid over the glass, strongest where the press landed and falling
  // off evenly to nothing at its radius. (uLight: its centre, its radius, how white.)
  float white = uLight.w > 0.0 ? uLight.w * max(1.0 - length(local - uLight.xy) / max(uLight.z, 1e-3), 0.0) : 0.0;
  if (uNearCount > 0.0) white = white * ownLight + lightNear;
  if (white > 0.0) glass = mix(glass, vec3(1.0), min(white, 1.0));

  // Caustic: warm light gathering inside the bottom edge.
  glass += vec3(1.0, 0.92, 0.86) * smoothstep(0.72, 0.98, depth) * down * uCaustic * lit;

  // Bordered body (outline buttons): a flat line just inside the edge.
  glass = mix(glass, lineColor, smoothstep(-lineWidth - aa, -lineWidth + aa, dist) * lineAlpha);
  // An outline on the very edge, over that line: what is left of the line shows just inside it.
  if (uOutlineWidth > 0.0) glass = mix(glass, uOutline.rgb, smoothstep(-uOutlineWidth - aa, -uOutlineWidth + aa, dist) * uOutline.a);
  // The light on a bezel's rim (Glisse's, as iOS draws it): a line brightest at the very edge
  // and gone 1.22px in, slightly bowed. A light from the upper left lights the left side and the
  // top, its echo the right side and the bottom; it fades out over the corners between and is a
  // little wider on the two it faces.
  if (uBezelShine > 0.0) {
    float toLight = abs(dir.x + dir.y);
    float along = max(-dist, 0.0) / (1.22 * uCssPx * sqrt(max(1.0, toLight)));
    if (along < 1.0) glass = mix(glass, vec3(1.0), uBezelShine * pow(min(1.0, toLight), 1.5) * (1.0 - pow(along, 1.5)));
  }
  // ...and the line of a blob with its own glass, in its own shade.
  glass = mix(glass, vec3(uBlobLine.w), smoothstep(-uBlobLine.x - aa, -uBlobLine.x + aa, dist) * uBlobLine.y * own);
#ifdef FACE
  if (frameHere > 0.0 && dist > -18.0 * uCssPx) {
    float px = uDevicePx / uCssPx;
    float d = dist / uCssPx;
    vec3 framed = faceFinish(clamp(glass, 0.0, 1.0), frameOut, d, px, uFrame.xy, 0.0);
    // Colour brighter than what is under the rim spills onto it, as on the Card. (It is read from
    // the glass's own picture of the page, so from no further off than that has room for.)
    if (d > -12.0) {
      float wash = 1.0 + min(d, 0.0) / 12.0;
      vec2 edge = uCenter + local - frameOut * dist;
      vec2 ray = frameOut * 24.0 * uCssPx;
      float lod = log2(max(12.0 * uCssPx * uUnit, 1.0));
      vec3 nearby = 0.4 * backdrop(toUv(edge + ray * 0.33), lod) + 0.35 * backdrop(toUv(edge + ray * 0.66), lod) + 0.25 * backdrop(toUv(edge + ray), lod);
      vec3 delta = max(nearby - backdrop(toUv(edge), lod), vec3(0.0));
      float peak = max(max(delta.r, delta.g), delta.b);
      float hue = max(max(nearby.r, nearby.g), nearby.b) - min(min(nearby.r, nearby.g), nearby.b);
      if (peak > 0.0 && hue > 0.008) {
        float bevel = faceLine(-d, 1.2, px) / max(faceCover(d, px), 1e-4);
        framed += (1.0 - framed) * delta * inversesqrt(0.05 + peak) * smoothstep(0.008, 0.075, hue) * (0.3 * wash * wash + 0.76 * bevel);
      }
    }
    glass = mix(glass, framed, frameHere);
  }
  if (blends && uFaceAim >= 0.0) glass = mix(glass, faceBody, faceShare);
#endif
  vec4 col = mix(outsideCol, vec4(clamp(glass, 0.0, 1.0), 1.0), mask * cover);
  // Front layer (selected labels) sits on the frosted pill and fades as the lens clears.
  vec4 fg = texture(uFront, gl_FragCoord.xy / uSize) * mask * cover * uFrost * step(0.5, uTextured);
  outColor = fg + col * (1.0 - fg.a);
}
`;function pr(){let a=document.createElement("canvas"),e=a.getContext("webgl2",{alpha:!0,premultipliedAlpha:!0,antialias:!1,depth:!1,stencil:!1});if(!e)return null;let r=(t,n)=>{let i=e.createShader(t);return i?(e.shaderSource(i,n),e.compileShader(i),i):null},u=r(e.VERTEX_SHADER,fr),s=r(e.FRAGMENT_SHADER,Co),f=e.createProgram();if(!u||!s||!f)return null;if(e.attachShader(f,u),e.attachShader(f,s),e.linkProgram(f),!e.getProgramParameter(f,e.LINK_STATUS)){for(let t of[u,s])e.getShaderParameter(t,e.COMPILE_STATUS)||console.warn("[liquid-glass] shader failed to compile",e.getShaderInfoLog(t));return null}e.useProgram(f),e.bindBuffer(e.ARRAY_BUFFER,e.createBuffer()),e.bufferData(e.ARRAY_BUFFER,new Float32Array([-1,-1,3,-1,-1,3]),e.STATIC_DRAW);let x=e.getAttribLocation(f,"a");e.enableVertexAttribArray(x),e.vertexAttribPointer(x,2,e.FLOAT,!1,0,0);let y=()=>{let t=document.createElement("canvas");return{canvas:t,ctx:t.getContext("2d")}},w=t=>{e.texParameteri(e.TEXTURE_2D,e.TEXTURE_WRAP_S,e.CLAMP_TO_EDGE),e.texParameteri(e.TEXTURE_2D,e.TEXTURE_WRAP_T,e.CLAMP_TO_EDGE),e.texParameteri(e.TEXTURE_2D,e.TEXTURE_MAG_FILTER,e.LINEAR),e.texParameteri(e.TEXTURE_2D,e.TEXTURE_MIN_FILTER,t?e.LINEAR_MIPMAP_LINEAR:e.LINEAR)},g=t=>{let n=e.createTexture();return e.bindTexture(e.TEXTURE_2D,n),e.texImage2D(e.TEXTURE_2D,0,e.RGBA,1,1,0,e.RGBA,e.UNSIGNED_BYTE,new Uint8Array(4)),w(t),t&&e.generateMipmap(e.TEXTURE_2D),n},d=y(),b=(t,n,i,l)=>t.tex&&t.w===n&&t.h===i?(e.bindTexture(e.TEXTURE_2D,t.tex),!1):(t.tex&&e.deleteTexture(t.tex),t.tex=e.createTexture(),e.bindTexture(e.TEXTURE_2D,t.tex),w(l),e.texStorage2D(e.TEXTURE_2D,l?Math.floor(Math.log2(Math.max(n,i)))+1:1,e.RGBA8,n,i),t.w=n,t.h=i,!0),E=(t,n,i,l)=>{let m=n.width,c=n.height;if(b(t,m,c,i)&&(l=null),l&&d.ctx){let o=Math.min(m,Math.max(d.canvas.width,l.w)),v=Math.min(c,Math.max(d.canvas.height,l.h));(d.canvas.width!==o||d.canvas.height!==v)&&(d.canvas.width=o,d.canvas.height=v),l={x:Math.min(l.x,m-o),y:Math.min(l.y,c-v),w:o,h:v};let S=d.ctx;S.globalCompositeOperation="copy",S.imageSmoothingEnabled=!1,S.drawImage(n,l.x,l.y,l.w,l.h,0,0,l.w,l.h),e.texSubImage2D(e.TEXTURE_2D,0,l.x,c-l.y-l.h,e.RGBA,e.UNSIGNED_BYTE,d.canvas)}else l=null,e.texSubImage2D(e.TEXTURE_2D,0,0,0,e.RGBA,e.UNSIGNED_BYTE,n);return i&&e.generateMipmap(e.TEXTURE_2D),l??null},C=y(),G=y();if(!C.ctx||!G.ctx)return null;let N=12,$=new Map,Q=0,ae=(t,n)=>{let i=y();return i.canvas.width=t,i.canvas.height=n,i},T=(t,n,i,l)=>{let m=`${t}x${n}|${i}x${l}`,c=$.get(m);if(!c){if($.size>=N){let o="",v=1/0;for(let[L,z]of $)z.used<v&&([o,v]=[L,z.used]);let S=$.get(o);for(let L of S?[S.back,S.front]:[])L&&(L.canvas.width=L.canvas.height=0);$.delete(o)}$.set(m,c={back:ae(t,n),front:null,used:0})}return i&&!c.front&&(c.front=ae(i,l)),c.used=++Q,c},k={most:2},V=(t,n)=>{let i=t.refraction;if(!i||t.blob?.material||O(i.blurMix??1)<1)return 0;let l=Math.max(0,i.blur??0)*Math.min(1,Math.max(.05,t.tune?.frostEdge??1))*n;return l>0?O(Math.floor(Math.log2(l*.8)-.5),0,k.most):0},D=new Map,se=y();if(!se.ctx)return null;let Z=[],ue=new Map,Ce=.5,Ae=new Set,ie=.25,ve=2,Pe=document.createElement("canvas"),pe=Pe.getContext("2d",{willReadFrequently:!0}),K=t=>{if(!pe)return null;let n=Math.max(1,Math.round(t.width*ie)),i=Math.max(1,Math.round(t.height*ie));return(Pe.width<n||Pe.height<i)&&(Pe.width=Math.max(Pe.width,n),Pe.height=Math.max(Pe.height,i)),pe.globalCompositeOperation="copy",pe.imageSmoothingQuality="high",pe.drawImage(t,0,0,t.width,t.height,0,0,n,i),pe.getImageData(0,0,n,i).data},yt=(t,n)=>{if(t.length!==n.length)return!0;for(let i=0;i<t.length;i++)if(Math.abs(t[i]-n[i])>ve)return!0;return!1},ce,ne=()=>{if(ce!==void 0)return ce;ce=null;let t=r(e.FRAGMENT_SHADER,mr),n=e.createProgram(),i=e.createFramebuffer();return!t||!n||!i||(e.attachShader(n,u),e.attachShader(n,t),e.bindAttribLocation(n,x,"a"),e.linkProgram(n),!e.getProgramParameter(n,e.LINK_STATUS))?null:(e.useProgram(n),e.uniform1i(e.getUniformLocation(n,"uWas"),4),e.uniform1i(e.getUniformLocation(n,"uNext"),5),e.useProgram(U.program),ce={program:n,at:e.getUniformLocation(n,"uMix"),fbo:i,sure:!1})},ge=t=>{[t.pic,t.next]=[t.next,t.pic],t.since=0},tt=(t,n,i,l)=>{let m=ne();if(!m)return ge(t);if(e.activeTexture(e.TEXTURE4),e.bindTexture(e.TEXTURE_2D,t.was.tex),e.activeTexture(e.TEXTURE5),e.bindTexture(e.TEXTURE_2D,t.next.tex),e.activeTexture(e.TEXTURE2),b(t.pic,t.w,t.h,!0),e.bindFramebuffer(e.FRAMEBUFFER,m.fbo),e.framebufferTexture2D(e.FRAMEBUFFER,e.COLOR_ATTACHMENT0,e.TEXTURE_2D,t.pic.tex,0),!m.sure&&(m.sure=!0,e.checkFramebufferStatus(e.FRAMEBUFFER)!==e.FRAMEBUFFER_COMPLETE))return e.bindFramebuffer(e.FRAMEBUFFER,null),ce=null,ge(t);e.viewport(0,0,t.w,t.h),e.useProgram(m.program),e.uniform4f(m.at,t.dx,t.dy,n,0),e.drawArrays(e.TRIANGLES,0,3),e.bindFramebuffer(e.FRAMEBUFFER,null),e.useProgram(U.program),e.viewport(0,0,i,l),e.generateMipmap(e.TEXTURE_2D)},J=400,ot=2e3,Gt=!1,na=!1,Dt={back:g(!0),front:g(!1)};e.activeTexture(e.TEXTURE3),e.bindTexture(e.TEXTURE_2D,Dt.front),e.activeTexture(e.TEXTURE0);let Ba=120,Aa={reach:48,after:600};e.pixelStorei(e.UNPACK_FLIP_Y_WEBGL,!0),e.pixelStorei(e.UNPACK_PREMULTIPLY_ALPHA_WEBGL,!0);let at={area:15e4,sigma:5,texel:2.5,most:3},B={tex:null,fbo:null,w:0,h:0,broken:!1},Va=(t,n)=>{if(B.broken)return!1;if(B.tex&&B.w>=t&&B.h>=n)return!0;let i=Math.max(B.w,t),l=Math.max(B.h,n);return B.tex&&e.deleteTexture(B.tex),B.tex=e.createTexture(),e.activeTexture(e.TEXTURE3),e.bindTexture(e.TEXTURE_2D,B.tex),w(!1),e.texStorage2D(e.TEXTURE_2D,1,e.RGBA8,i,l),B.fbo??=e.createFramebuffer(),e.bindFramebuffer(e.FRAMEBUFFER,B.fbo),e.framebufferTexture2D(e.FRAMEBUFFER,e.COLOR_ATTACHMENT0,e.TEXTURE_2D,B.tex,0),B.broken=e.checkFramebufferStatus(e.FRAMEBUFFER)!==e.FRAMEBUFFER_COMPLETE,e.bindFramebuffer(e.FRAMEBUFFER,null),B.w=i,B.h=l,!B.broken},Se=t=>(e.useProgram(t),e.uniform1i(e.getUniformLocation(t,"uBack"),0),e.uniform1i(e.getUniformLocation(t,"uFront"),1),e.uniform1i(e.getUniformLocation(t,"uAround"),2),e.uniform1i(e.getUniformLocation(t,"uFrostPic"),3),{program:t,at:new Map,held:new Map,frostPassAt:e.getUniformLocation(t,"uFrostPass"),frostPassHeld:0}),St=Se(f),U=St,W,Ot=()=>{if(W!==void 0)return;W=null;let t=r(e.FRAGMENT_SHADER,Co.replace(`
`,`
#define FACE
`)),n=e.createProgram();!t||!n||(e.attachShader(n,u),e.attachShader(n,t),e.bindAttribLocation(n,x,"a"),e.linkProgram(n),W={started:n})},oa=()=>(Ot(),W?W.ready?W.ready:e.getProgramParameter(W.started,e.LINK_STATUS)?W.ready=U=Se(W.started):(console.warn("[liquid-glass] the frosted surface failed to compile",e.getAttachedShaders(W.started)?.map(t=>e.getShaderInfoLog(t)).join(" ")),W=null,St):St),Ya=t=>{let{at:n}=U;return n.has(t)||n.set(t,e.getUniformLocation(U.program,t)),n.get(t)??null},rt=[],kt=[],ft=[],M=(t,n,i,l,m)=>{kt.push(t),ft.push(i===void 0?1:l===void 0?2:m===void 0?3:4),rt.push(n,i??0,l??0,m??0)},ja=()=>{let{held:t}=U;for(let n=0;n<kt.length;n++){let i=n*4,l=rt[i],m=rt[i+1],c=rt[i+2],o=rt[i+3],v=t.get(kt[n]);if(v&&v[0]===l&&v[1]===m&&v[2]===c&&v[3]===o)continue;v?[v[0],v[1],v[2],v[3]]=[l,m,c,o]:t.set(kt[n],v=[l,m,c,o]);let S=Ya(kt[n]);ft[n]===1?e.uniform1f(S,l):ft[n]===2?e.uniform2f(S,l,m):ft[n]===3?e.uniform3f(S,l,m,c):e.uniform4f(S,l,m,c,o)}},Rt=new WeakMap,Ke=new Set,mt=window.matchMedia("(prefers-reduced-motion: reduce)"),ma=!1,Yt=document.createElement("canvas");Yt.width=Yt.height=1;let Nt=Yt.getContext("2d",{willReadFrequently:!0}),ra=/^(?:#[0-9a-f]{3,8}|(?:rgba?|hsla?|hwb|lab|lch|oklab|oklch|color)\([^()]*\)|black|white|transparent)$/i,jt=new Map,R=t=>{if(!Nt)return[1,1,1,1];let n=ra.test(t)&&!/currentcolor/i.test(t),i=n?jt.get(t):void 0;if(i)return[i[0],i[1],i[2],i[3]];let l=document.createElement("span");l.style.color=t,document.body.appendChild(l);let m=getComputedStyle(l).color;l.remove(),Nt.clearRect(0,0,1,1),Nt.fillStyle=m,Nt.fillRect(0,0,1,1);let[c,o,v,S]=Nt.getImageData(0,0,1,1).data;return n&&(jt.size>400&&jt.clear(),jt.set(t,[c/255,o/255,v/255,S/255])),[c/255,o/255,v/255,S/255]},we={x:0,y:0,active:!1,moved:!1,mix:0},de={x:0,y:0,over:null,id:-1},qe=new Map,sa=!1,We=t=>t.canvas.parentElement,ke=t=>!!t.blob&&Math.abs(de.x-(t.sx-t.bodyX+t.blob.x))<=t.blob.hx&&Math.abs(de.y-(t.sy+t.blob.y))<=t.blob.hy,Pa=(t,n)=>{if((Math.abs(de.x-n.sx)>n.hx||Math.abs(de.y-n.sy)>n.hy)&&!ke(n))return!1;if(n.free)return!0;let i=We(t);return!!i&&de.over instanceof Node&&i.contains(de.over)&&!i.matches(':disabled, [data-disabled], [aria-disabled="true"]')},Dn=t=>{let n=We(t);for(let[i,l]of qe){let m=We(i);if(i!==t&&!l.free&&i.visible&&n&&m&&m!==n&&n.contains(m)&&Pa(i,l))return!1}return!0},Ka=(t,n,i)=>{let l=qe.get(t);if(!l)return!1;let m=l.press||l.key,c=ht.on&&m?ht.press:0;if(i){let o=l.glow.x!==c;return l.glow.x=c,l.glow.v=0,o}return Pt(l.glow,c,m?{omega:2*Math.PI/Math.max(ht.rise,.01),zeta:O(1-ht.riseBounce,.05,1)}:{omega:2*Math.PI/Math.max(ht.fade,.01),zeta:1},n)},pa=":is([role=option],[role=menuitem],[data-glass-item],[data-glass-pick])",pt=new Map,ia=(t,n=!1)=>{if(n)return{...ia(t),...dr};if(t<=0)return La;if(t>=1)return fn;let i={...La};for(let l of Object.keys(i))i[l]=Ue(La[l],fn[l],t);return i},Kt=(t,n,i,l,m,c=!1,o=!1)=>{let v=We(t);if(!v)return null;let S=pt.get(t);S||pt.set(t,S={glow:{x:0,v:0},spread:{x:0,v:0},x:0,y:0,hold:0,level:0,small:0,height:0,by:-1,key:!1,choice:!1,halo:!1,brief:!1});let L=v.getBoundingClientRect();S.glow.x<.08&&(S.spread.x=S.spread.v=0),S.x=n===void 0?0:O(n-(L.left+L.width/2),-L.width/2,L.width/2),S.y=i===void 0?0:O(i-(L.top+L.height/2),-L.height/2,L.height/2),S.choice=!!l,S.halo=c,S.brief=o,S.height=(l??m??v).offsetHeight,S.small=l?0:1-It(2,2.4,(m??v).offsetWidth/Math.max(S.height,1));let z=ia(S.small,S.brief),I=t.button===!0?1:t.flash??1;return S.level=Math.min(Math.max(S.glow.x,0)+(l?z.select:I),z.stack*I),S.hold=z.hold,F(),S},ga=(t,n,i)=>{let l=pt.get(t);if(!l)return!1;if(i){let L=l.glow.x!==0;return l.glow.x=l.glow.v=l.spread.x=l.spread.v=l.hold=0,L}let m=l.by!==-1||l.key||l.hold>0,c=l.hold>0;l.hold=Math.max(0,l.hold-n);let o=ia(l.small,l.brief),v=Pt(l.glow,m?l.level:0,{omega:m?o.riseSpeed:o.fadeSpeed,zeta:1},n),S=Pt(l.spread,m||l.glow.x>.004?1:0,{omega:o.spreadSpeed,zeta:1},n);return c||v||S&&l.glow.x>.004},la=t=>{let n=pt.get(t);if(!n||n.glow.x<=.004)return;let i=ia(n.small,n.brief),l=Math.max(.5,t.grow??1),m=O(n.spread.x),c=n.choice?i.selectReach+i.selectSpread*m:i.reach+i.spread*m;return{x:n.x/l,y:n.y/l,r:n.height*c,amount:Math.max(0,n.glow.x)*i.amount,blob:1,halo:n.halo?{around:"body",amount:i.halo}:void 0}},it=new Map,ua=t=>{let n=it.get(t);return n||it.set(t,n={x:{x:0,v:0},y:{x:0,v:0},by:null,driftX:0,driftY:0,own:null,moved:"",scaled:""}),n},Ja=(t,n)=>{let i=t.getBoundingClientRect();return{x:i.left+i.width/2-n.x.x,y:i.top+i.height/2-n.y.x}},Lt=(t,n)=>{n.by=null,t.held=!1},Jt=(t,n,i)=>{let l=it.get(t);if(!l&&t.grow===void 0)return!1;let m=We(t);if(!m)return!1;let c=l??ua(t);c.by&&(t.pull!==!0||!Te.on)&&Lt(t,c);let o=1,v=1,S=!1;if(i)c.x.x=c.x.v=c.y.x=c.y.v=c.driftX=c.driftY=0;else if(c.by||c.x.x!==0||c.y.x!==0||c.x.v!==0||c.y.v!==0||c.driftX!==0||c.driftY!==0){let Ne=Math.max(m.offsetWidth,1),_=Math.max(m.offsetHeight,1),Re=Math.max(Ne,_),He=Re<=Te.smallUntil,Xe=0,Je=0,Y=c.by;if(Y){let Ge=Ja(m,c),Bt=He?Y.nowX-Y.x-(Ge.x-Y.cx):Y.nowX-O(Y.nowX,Ge.x-Ne/2,Ge.x+Ne/2),bt=He?Y.nowY-Y.y-(Ge.y-Y.cy):Y.nowY-O(Y.nowY,Ge.y-_/2,Ge.y+_/2),ha=He?Te.smallReach+Te.smallReachPerPx*Re:Math.min(Te.reachMax,Te.reach+Te.reachPerPx*Re);Xe=Eo(Bt,ha,Te.resistance),Je=Eo(bt,ha,Te.resistance),n>0&&(c.driftX+=((Ge.x-Y.lastX)/n-c.driftX)*Math.min(1,n*Te.driftIn),c.driftY+=((Ge.y-Y.lastY)/n-c.driftY)*Math.min(1,n*Te.driftIn)),Y.lastX=Ge.x,Y.lastY=Ge.y}else c.driftX=Math.abs(c.driftX)<1?0:c.driftX*Math.exp(-n*Te.driftOut),c.driftY=Math.abs(c.driftY)<1?0:c.driftY*Math.exp(-n*Te.driftOut);let q=Y?{omega:2*Math.PI/(Te.follow+Te.followPerPx*Y.size),zeta:1}:{omega:2*Math.PI/Te.release,zeta:1-Te.releaseBounce},Zt=Pt(c.x,Xe,q,n),ut=Pt(c.y,Je,q,n),Qe=He?Te.smallStretchMax:Te.stretchMax,Ea=(Ge,Bt,bt)=>Math.min(Qe,Te.stretch*Math.abs(Ge.x)/Bt+Te.stretchPerSpeed*Math.abs(Ge.v)+Te.stretchPerDrift*Math.abs(bt)),Ze=Ea(c.x,Ne,c.driftX),fe=Ea(c.y,_,c.driftY);o=(1+Ze)/Math.sqrt(1+fe),v=(1+fe)/Math.sqrt(1+Ze),S=!!Y||Zt||ut||c.driftX!==0||c.driftY!==0}let L=Math.abs(c.x.x)>.01||Math.abs(c.y.x)>.01,z=`${c.x.x.toFixed(3)}px`,I=`${c.y.x.toFixed(3)}px`,h=L?c.own?`calc(${c.own[0]} + ${z}) calc(${c.own[1]??"0px"} + ${I})`:`${z} ${I}`:"",P=t.grow??1,X=Math.abs(o-1)<1e-4&&Math.abs(v-1)<1e-4,A=X?P===1?"":P.toFixed(4):`${(P*o).toFixed(5)} ${(P*v).toFixed(5)}`;(h!==c.moved||A!==c.scaled)&&(S=!0),h!==c.moved&&(m.style.translate=c.moved=h),A!==c.scaled&&(m.style.scale=c.scaled=A);let Me=t.pulled??(t.pulled={x:0,y:0,sx:1,sy:1});return Me.x=L?c.x.x:0,Me.y=L?c.y.x:0,Me.sx=X?1:o,Me.sy=X?1:v,S},Ga=t=>{let n=we.x-t.screenX,i=we.y-t.screenY,l=Math.hypot(n,i),m=t.cursorLight||t.face?.follow?we.mix:0;return{aim:m>0&&l>.5?Math.round(Math.atan2(i,n)*(360/Math.PI))*Math.PI/360:-Math.PI/2,mix:m}},Qa=(t,n)=>{let i=ht.on&&n.pointerLight!==!1?O(t.glow.x):0;if(i<=0)return null;let l=.2126*n.surface[0]+.7152*n.surface[1]+.0722*n.surface[2],m=t.onBlob&&t.blob?Math.max(t.blob.hx,t.blob.hy):Math.max(n.hx,n.hy),c=O(ht.size*2*m,ht.sizeMin,Math.max(ht.sizeMin,ht.sizeMax));return[t.x,t.y,c,i*O(Ue(ht.strengthDark,ht.strength,It(.25,.6,l)))]},ba=4,xa=Array.from({length:ba},(t,n)=>["uNear","uNearShape","uNearTint","uNearLine","uNearLook","uNearShade","uNearMirror","uNearGlow","uNearLight"].map(i=>`${i}[${n}]`)),yn=Array.from({length:ba},(t,n)=>`uNearPair[${n}]`),Ht=xa[0].length*4+2,zt=t=>t.refraction?t.strength*Math.max(0,t.tune?.mirror??1)*O((1-(t.face?.kitLight??t.refraction.frost))/.4):0,Xt=t=>{let n=t.reflection?O(t.reflection.height*te.reach,te.reachMin,Math.max(te.reachMin,te.reachMax)):0;return{deep:Math.max(.01,te.depth)*Math.max(1,Math.min(t.hx,t.hy,n||1/0)),reach:zt(t)>0&&t.reflection?n:0,soft:Math.max(0,te.soft)*n}},nt=new Map,Za=new Set,Et=!1,vn=(t,n)=>{let i=We(t);if(!i||!n||n.width<2||n.height<2)return null;let l=n.scale&&n.scale>0?n.scale:1,m=Math.max(0,Math.min(n.radius,n.hx-.5,n.hy-.5)),c=n.refraction?(n.band??0)*n.unit:0;return{v:t,m:n,host:i,dialog:i.closest('dialog, [role="dialog"], [role="alertdialog"]'),g:l,sx:n.screenX,sy:n.screenY,x:n.screenX+n.bodyX*l,y:n.screenY,hx:Math.max(n.hx,.5*n.unit)*l,hy:Math.max(n.hy,.5*n.unit)*l,r:m*l,fr:Math.min(Math.max(m,c),Math.max(0,Math.min(n.hx,n.hy)-.5))*l,rest:$a*n.unit*l,du:n.unit*l}},Da=t=>Number.parseInt(getComputedStyle(t).zIndex)||0,en=(t,n,i,l,m)=>{let c=1/t.du,o=n.m,v=o.refraction,S=o.border?Math.max(0,o.borderWidth??1):0,L=o.border??o.color;m.push((n.x-t.sx)*c,(n.y-t.sy)*c,n.hx*c,n.hy*c),m.push(n.r*c,n.fr*c,Math.max(i*c,.001),Math.max(o.bevel,2)*n.du*c),m.push(o.color[0],o.color[1],o.color[2],v?O(v.frost):0),m.push(L[0],L[1],L[2],S>0?O(o.borderAlpha??1):0),m.push((v?.refract??0)*n.du*c,v?1:0,S*n.g*c,Ga(o).aim),m.push(o.shadow*o.strength,o.shadowSoftness*n.du*c,o.shadowOffset*n.du*c,n.du*c);let z=Xt(o),I=zt(t.m);m.push(z.deep*n.g*c,z.reach*n.g*c,z.soft*n.g*c,I>0?zt(o)/I:0);let h=o.glow??la(n.v);h?m.push((n.sx+h.x*n.g-t.sx)*c,(n.sy+h.y*n.g-t.sy)*c,h.r*n.g*c,Math.max(0,h.amount)):m.push(0,0,1,0);let P=qe.get(n.v),X=P?Qa(P,o):null;X?m.push((n.sx+X[0]*n.g-t.sx)*c,(n.sy+X[1]*n.g-t.sy)*c,X[2]*n.g*c,X[3]):m.push(0,0,1,0);let[A,Me]=[Da(t.host),Da(n.host)];m.push((A!==Me?Me>A:t.host.compareDocumentPosition(n.host)&Node.DOCUMENT_POSITION_FOLLOWING)?1:0,l)},tn=t=>{let n=[],i=new Set;for(let o of Ke){if(o.button!==!0||!o.visible)continue;i.add(o);let v=t.get(o);v===void 0&&t.set(o,v=o.lens(!1));let S=vn(o,v);S&&n.push(S)}Za=i;let l=new Set,m=new Set,c=new Set;for(let o of n){let v=[];for(let h of n){if(h===o||o.dialog!==h.dialog||o.host.contains(h.host)||h.host.contains(o.host))continue;let P=_n(Math.min(o.rest,h.rest));if(P<=0)continue;let X=Math.max(Math.abs(h.x-o.x)-o.hx-h.hx,Math.abs(h.y-o.y)-o.hy-h.hy),A=P*(1-It(.5,1,X/P));A>.05&&v.push({b:h,gap:X,k:A,join:(1-It(P/4,P/2,X))*O(Vt.light)})}v.sort((h,P)=>h.gap-P.gap);let S=[],L=[];for(let{b:h,k:P,join:X}of v.slice(0,ba))en(o,h,P,X,S),L.push(h.host);let z=nt.get(o.v);((z?.length??0)!==S.length||S.some((h,P)=>h!==z[P]))&&l.add(o.v),S.length?(nt.set(o.v,S),c.add(o.v)):nt.delete(o.v);let I=o.v.near??[];(I.length!==L.length||L.some(h=>!I.includes(h)))&&(o.v.near=L.length?L:void 0,m.add(o.v))}for(let o of[...nt.keys()])c.has(o)||(nt.delete(o),l.add(o));return{changed:l,regrouped:m}},Oa={grain:32,most:.85},Mn=(t,n,i,l,m,c)=>{let o=n.refraction;if(!o?.part||c||n.face||(o.blur??0)>0||(o.radial??0)>0||o.bezel&&o.bezel.depth>0||o.magnify<=-1||n.blob||n.droplet&&n.droplet.r>0||n.droplets?.length||t.button===!0&&Vt.on&&nt.get(t)?.length)return null;let v=n.unit,S=o.magnify>=0?1:1/(1+o.magnify),L=Math.max(n.hx,v/2)+2,z=Math.max(n.hy,v/2)+2,I=Math.abs(o.refract)*(1+.35*Math.abs(o.dispersion))*v,h=Math.max(o.blurCenter,o.blurEdge)+Math.log2(Math.max(v*i/2.27,.001)),P=2**(Math.ceil(Math.max(h,0))+2)+4,X=(Re,He,Xe)=>{let Je=Math.max(0,Math.floor(O(Re*i,0,Xe)-P)),Y=Math.min(Xe,Math.ceil(O(He*i,0,Xe)+P)),q=Math.min(Xe,Math.ceil((Y-Je)/Oa.grain)*Oa.grain);return[Math.max(0,Math.min(Je,Xe-q)),q]},[A,Me]=X(n.cx+Math.min(0,S*(n.bodyX-L))-I,n.cx+Math.max(0,S*(n.bodyX+L))+I,l),[Ne,_]=X(n.cy-S*z-I,n.cy+S*z+I,m);return Me*_<Oa.most*l*m?{x:A,y:Ne,w:Me,h:_}:null},he=(t,n)=>!t||!!n&&t.x<=n.x&&t.y<=n.y&&t.x+t.w>=n.x+n.w&&t.y+t.h>=n.y+n.h,ca={pad:3,most:.85},vt=(t,n,i,l,m,c)=>{if(m||c||t.blob||t.droplet&&t.droplet.r>0||t.droplets?.length)return null;let o=t.unit,v=Math.max(t.hx/o,.5),S=Math.max(t.hy/o,.5),L=v,z=S,I=S;if(t.face){let Re=(2.6*t.face.shadow.sigma+t.face.shadow.y+3)/o;L=v+Re,z=S+Re,I=S+Re}if((!t.face||(t.face.share??1)<1)&&t.shadow*t.strength>0){let Re=t.shadowSoftness,He=t.shadowOffset;if(!(Re>0)||!Number.isFinite(He))return null;L=Math.max(L,v+1.5*Re),z=Math.max(z,S+Math.max(0,Re-He,1.5*Re-1.6*He)),I=Math.max(I,S+Math.max(0,Re+He,1.5*Re+1.6*He))}let h=o*n,P=(t.cx+t.bodyX)/o,X=t.cy/o,A=Math.max(0,Math.floor((P-L)*h)-ca.pad),Me=Math.min(i,Math.ceil((P+L)*h)+ca.pad),Ne=Math.max(0,Math.floor((X-z)*h)-ca.pad),_=Math.min(l,Math.ceil((X+I)*h)+ca.pad);return Me>A&&_>Ne&&(Me-A)*(_-Ne)<ca.most*i*l?{x:A,y:Ne,w:Me-A,h:_-Ne}:null},an=(t,n,i,l,m=!1,c=!1)=>{let o=l!==void 0?l:t.lens(n),v=Rt.get(t);if(v||Rt.set(t,v={sent:[],box:""}),!o||o.width<2||o.height<2){t.ctx.clearRect(0,0,t.canvas.width,t.canvas.height),v.sent.length=0;return}let S=`${o.left}|${o.top}|${o.width}|${o.height}`;if(S!==v.box){v.box=S;let p=t.canvas.style;p.left=`${o.left}px`,p.top=`${o.top}px`,p.width=`${o.width}px`,p.height=`${o.height}px`}let L=Math.min(window.devicePixelRatio||1,2),z=Math.max(2,Math.round(o.width*L)),I=Math.max(2,Math.round(o.height*L));(t.canvas.width!==z||t.canvas.height!==I)&&(t.canvas.width=z,t.canvas.height=I,v.sent.length=0);let h=o.unit,P=o.refraction,X=!0,A,Me,Ne=!!P&&P.paint.length>1,_=V(o,L),Re=P?.part?Mn(t,o,L,z,I,_):null;if(P){A=D.get(t),A||D.set(t,A={back:{tex:null,w:0,h:0},front:{tex:null,w:0,h:0},w:0,h:0,skip:0,at:0,held:null,near:-1/0});let p=performance.now(),xe=A.w===z&&A.h===I&&A.skip===_,H=he(A.held,Re);we.active&&Math.abs(we.x-o.screenX)<=o.width/2+Aa.reach&&Math.abs(we.y-o.screenY)<=o.height/2+Aa.reach&&(A.near=p);let Be=c&&p-A.near>Aa.after;if(X=!i&&xe&&H&&(m||Be||p-A.at<Ba),!X){let Ie=_?Math.max(2,Math.ceil(z/2**_)):z,$e=_?Math.max(2,Math.ceil(I/2**_)):I,ee=T(Ie,$e,Ne?z:0,Ne?I:0);ee.back.ctx.setTransform(1,0,0,1,0,0),ee.back.ctx.clearRect(0,0,Ie,$e),_?ee.back.ctx.setTransform(Ie/o.width,0,0,$e/o.height,0,0):ee.back.ctx.setTransform(L,0,0,L,0,0),Ne&&ee.front&&(ee.front.ctx.setTransform(1,0,0,1,0,0),ee.front.ctx.clearRect(0,0,z,I),ee.front.ctx.setTransform(L,0,0,L,0,0)),X=P.paint(ee.back.ctx,(ee.front??G).ctx)===!1&&xe&&H,X||(Me=ee,A.w=z,A.h=I,A.skip=_,A.at=p)}}rt.length=kt.length=ft.length=0;let He=P?O((1-(o.face?.kitLight??P.frost))/.4):0,Xe=o.strength*Math.max(0,o.tune?.mirror??1)*He,Je=!!o.face&&o.face.kitLight===void 0,Y=Je||Xe>.001?o.reflection:void 0;if(n&&o.reflection&&!Y){let p=ue.get(t);p&&(p.due=!0)}let q,Zt=!1,ut,Qe=-1;if(Y){let p=ue.get(t);p||(te.fade>0&&ne(),ue.set(t,p={pic:{tex:null,w:0,h:0},was:{tex:null,w:0,h:0},next:{tex:null,w:0,h:0},since:0,over:0,even:!1,dx:0,dy:0,glance:null,w:0,h:0,at:0,left:0,top:0,reach:0,due:!0,timer:0,busy:!1})),ut=p;let xe=p,H=O(Y.height*te.reach,Je?84:te.reachMin,Math.max(te.reachMin,te.reachMax,Je?84:0)),Be=Math.max(2,Math.ceil((o.width+2*H)*Ce)),Ie=Math.max(2,Math.ceil((o.height+2*H)*Ce)),$e=performance.now();if((n||Y.live&&i||p.w!==Be||p.h!==Ie||p.reach!==H)&&(p.due=!0),!(p.due&&p.w&&t.around==="moving"&&!Y.live)){if(p.due&&p.w&&Gt&&!Y.live&&$e-p.at<ot)p.busy=!0;else if(p.due&&p.w&&$e-p.at<J)p.timer||(p.timer=window.setTimeout(()=>{xe.timer=0,ue.get(t)===xe&&(t.repaint=!0,F())},J-($e-p.at)));else if(p.due){p.due=!1,(se.canvas.width!==Be||se.canvas.height!==Ie)&&(se.canvas.width=Be,se.canvas.height=Ie);let ee=se.ctx;ee.setTransform(1,0,0,1,0,0),ee.clearRect(0,0,Be,Ie),ee.setTransform(Ce,0,0,Ce,H*Ce,H*Ce),Y.paint(ee,H),q=p,p.since&&$e-p.since>=p.over&&ge(p);let st=Math.max(0,Y.live?Math.min(te.fade,J):te.fade),wt=p.pic.tex!==null&&p.w===Be&&p.h===Ie&&p.reach===H,fa=st>0?K(se.canvas):null;wt&&fa&&p.glance&&yt(fa,p.glance)&&ne()?(Zt=!0,p.since=$e,p.over=st,p.even=!!Y.live,p.dx=(o.left-p.left)*Ce/Be,p.dy=-(o.top-p.top)*Ce/Ie):wt||(p.since=0),p.glance=fa,p.w=Be,p.h=Ie,p.at=$e,p.left=o.left,p.top=o.top,p.reach=H,Z.push(p),X=!1}}if(p.since){X=!1;let ee=($e-p.since)/p.over;Qe=ee>=1?1:p.even?ee:.5-.5*Math.cos(Math.PI*ee),ee<1&&Ae.add(t)}M("uAroundBox",(p.left-o.left-p.reach)/h,(p.top-o.top-p.reach)/h,p.w/Ce/h,p.h/Ce/h),M("uAroundScale",Ce*h),M("uReach",H/h)}else M("uAroundBox",0,0,1,1),M("uAroundScale",1),M("uReach",0);M("uTextured",P?1:0),M("uRefract",P?.refract??0),M("uMag",P?.magnify??0),M("uDisp",P?.dispersion??0),M("uBlurCenter",P?.blurCenter??0),M("uBlurEdge",P?.blurEdge??0),M("uBlurShift",Math.log2(Math.max(h*L/2.27,.001))),M("uFrost",P?.frost??0),M("uBackSkip",_),M("uFrostBlur",Math.max(0,P?.blur??0)/h),M("uFrostMix",O(P?.blurMix??1));let Ea=Math.max(0,P?.radial??0);M("uRadial",Ea*window.innerWidth/h,Ea*window.innerHeight/h);let Ze=P?.bezel&&P.bezel.depth>0?P.bezel:void 0;M("uBezel",Ze?Ze.depth/h:0,Ze?Ze.bend/h:0,Ze?O(Ze.zoom??1,.25,8):1,Ze?Math.max(0,Ze.split??0):0),M("uBezelShine",Ze?O(Ze.shine??0):0);let fe=o.face;if(fe||P?.tab||o.frame){let p=o.frame;M("uFrame",p?.shine??0,p?.sheen??0,p?.hairline??0,p?.hairlineCap??0),M("uFrameOn",O(p?.body??0),p?1:0),M("uTab",P?.tab?.lift??0,P?.tab?.size??0,P?.tab?.zoom??1,P?.tab?.dark?1:0),M("uFace",fe?.lift??0,fe?.gain??0,fe?.curve??0,fe?.saturation??0),M("uFaceBend",fe?.bezel??0,fe?.pull??0,O(fe?.dim??0),fe?.gamma??1),M("uFaceLight",fe?.shine??0,fe?.sheen??0,fe?.hairline??0,fe?.hairlineCap??0),M("uFaceMore",O(fe?.share??1),Math.max(0,fe?.frost??P?.blur??0)/h,Math.max(1,fe?.spread??3)/h);let xe=fe?.tint;M("uFaceTint",xe?.color[0]??0,xe?.color[1]??0,xe?.color[2]??0,O(xe?.alpha??0)),M("uFaceMade",fe?.split??0,fe?.squircle?1:O(p?.body??0)),M("uFaceAim",fe?.kitLight!==void 0?-1:(fe?.follow??0)*Ga(o).mix),M("uFaceCast",fe?.shadow.y??0,fe?.shadow.sigma??1,fe?.shadow.alpha??0,P?.tab?.px??1)}M("uCssPx",1/h),M("uSize",z,I),M("uRoom",Math.max(0,o.room?.x??0)*L,Math.max(0,o.room?.top??0)*L),M("uUnit",h*L),M("uDevicePx",1/(h*L)),M("uCenter",o.cx/h,o.cy/h),M("uHalf",Math.max(o.hx/h,.5),Math.max(o.hy/h,.5));let Ge=Math.max(0,Math.min(o.radius,o.hx-.5,o.hy-.5)/h);M("uRadius",Ge);let Bt=P?Ze?Ze.depth/h:o.band??0:0;M("uBand",Bt);let bt=p=>Math.min(Math.max(p,Bt),Math.max(0,(Math.min(o.hx,o.hy)-.5)/h));M("uFieldRadius",bt(Ge));let[ha,za,on,kn]=o.corners?o.corners.map(p=>Math.max(0,Math.min(p,o.hx-.5,o.hy-.5)/h)):[Ge,Ge,Ge,Ge];M("uCorners",ha,za,on,kn),M("uFieldCorners",bt(ha),bt(za),bt(on),bt(kn)),M("uBodyX",o.bodyX/h),M("uDrop",(o.droplet?.x??0)/h,(o.droplet?.r??0)/h,(o.droplet?.k??0)/h);let j=o.droplets,En=j?Math.min(To.length,j.length):0;M("uDropCount",En);for(let p=0;p<En;p++)M(To[p],j[p].x/h,j[p].y/h,j[p].r/h,j[p].k/h);let ze=o.blob;M("uBlob",(ze?.x??0)/h,(ze?.y??0)/h,(ze?.hx??0)/h,(ze?.hy??0)/h),M("uBlobShape",(ze?.r??0)/h,(ze?.k??0)/h),M("uBlobNeck",(ze?.neck?.x??0)/h,(ze?.neck?.w??0)/h),M("uBlobFade",ze?.fade?.amount??0,ze?.fade?.reach??.5);let Tt=ze?.material;M("uBlobMat",O(Tt?.frost??0),Math.max(0,Tt?.blur??0)/h,Math.max(.05,Tt?.bendCurve??1.6),.35*Math.max(.05,Tt?.bendDepth??1)),M("uBlobLine",Math.max(0,Tt?.borderWidth??0)/h,O(Tt?.borderAlpha??0),Tt?1:0,O(Tt?.borderShade??1));let rn=Tt?.color??o.color;M("uBlobLook",rn[0],rn[1],rn[2],Math.max(0,Tt?.saturation??o.tune?.saturation??1)),M("uBevel",Math.max(o.bevel,2));let xt=o.tune??{};M("uRim",.55*o.strength*(xt.rim??1)),M("uCaustic",.08*o.strength*(xt.caustic??1)),M("uInner",.1*o.strength*(xt.inner??1)),M("uTopRefl",.3*o.strength*(xt.reflection??1)),M("uTopBase",.02*o.strength*(xt.reflection??1)),M("uRimWidth",Math.max(.05,xt.rimWidth??1)),M("uFresnel",.02*(xt.fresnel??1));let sn=o.reflection?O(o.reflection.height*te.reach,te.reachMin,Math.max(te.reachMin,te.reachMax)):0,Tn=Math.max(.01,te.depth)*Math.max(1,Math.min(o.hx,o.hy,sn||1/0))/h;M("uMirror",O(te.line)*Xe,te.band*Xe,Tn,O(te.dim)),M("uSoft",Math.max(0,te.soft)*sn/h);let ln=Math.max(te.near+te.mid+te.far,.001);M("uSeen",te.near/ln,te.mid/ln,te.far/ln,Math.max(0,te.gain)),M("uBounce",Math.max(0,te.bounce),O(te.tint)*He),M("uFall",Math.max(.05,te.fall)),M("uUnder",Math.max(0,te.under),Math.max(te.under+.001,te.underFull)),M("uBendCurve",Math.max(.05,xt.bendCurve??1.6)),M("uEdgeBand",.35*Math.max(.05,xt.bendDepth??1)),M("uSaturation",Math.max(0,xt.saturation??1)),M("uFrostEdge",Math.max(.05,xt.frostEdge??1)),M("uShadow",o.shadow*o.strength),M("uShadowSoft",o.shadowSoftness),M("uShadowOffset",o.shadowOffset),M("uShadowFlush",o.shadowFlush?1:0),M("uSurface",...o.surface),M("uColor",...o.color),M("uEdgeClear",o.edgeClear),M("uBorder",...o.border??o.color);let un=o.outline&&o.outline.alpha>0?Math.max(0,o.outline.width):0;M("uBorderWidth",o.border?(Math.max(0,o.borderWidth??1)+un)/h:0),M("uOutline",...o.outline?.color??o.color,un?O(o.outline.alpha):0),M("uOutlineWidth",un/h),M("uBorderAlpha",O(o.borderAlpha??1));let{aim:me,mix:ct}=Ga(o);M("uLightDir",Math.cos(me),Math.sin(me)),M("uLightMix",ct);let ye=o.glow??la(t);M("uGlow",(ye?.x??0)/h,(ye?.y??0)/h,(ye?.r??0)/h,Math.max(0,ye?.amount??0)),M("uGlowHalo",ye?.halo?ye.halo.around==="blob"&&ze?2:1:0,O(ye?.halo?.amount??0)),M("uGlowBlob",O(ye?.blob??1));let re=qe.get(t),_e=o.lightOf&&o.lightOf!==t?qe.get(o.lightOf):void 0;if(_e)re={..._e,x:_e.x+_e.sx-_e.bodyX-o.screenX,y:_e.y+_e.sy-o.screenY};else if(ht.on&&o.pointerLight!==!1){if(!re){let xe=We(t);re={glow:{x:0,v:0},x:0,y:0,press:!1,key:!1,free:!!xe&&getComputedStyle(xe).pointerEvents==="none",sx:0,sy:0,hx:0,hy:0,bodyX:0,blob:null,onBlob:!1},qe.set(t,re)}re.sx=o.screenX+o.bodyX,re.sy=o.screenY,re.hx=o.hx,re.hy=o.hy,re.bodyX=o.bodyX,re.blob=ze?{x:ze.x,y:ze.y,hx:ze.hx,hy:ze.hy}:null;let p=re.press||de.id!==-1&&Pa(t,re)&&Dn(t);p!==re.press&&(sa=!0,p&&(re.x=de.x-o.screenX,re.y=de.y-o.screenY,re.onBlob=ke(re)&&(Math.abs(de.x-re.sx)>re.hx||Math.abs(de.y-re.sy)>re.hy))),re.press=p}let De=re?Qa(re,o):null;De?M("uLight",De[0]/h,De[1]/h,De[2]/h,De[3]):M("uLight",0,0,1,0);let Oe=t.button===!0&&Vt.on?nt.get(t):void 0,et=Oe?Math.min(ba,Oe.length/Ht):0;M("uNearCount",et),et&&M("uNearFade",Math.max(.01,Vt.lightFade));for(let p=0;p<et;p++){let xe=xa[p];for(let H=0;H<xe.length;H++){let Be=p*Ht+H*4;M(xe[H],Oe[Be],Oe[Be+1],Oe[Be+2],Oe[Be+3])}M(yn[p],Oe[p*Ht+Ht-2],Oe[p*Ht+Ht-1])}if(X&&v.sent.length===rt.length&&rt.every((p,xe)=>p===v.sent[xe]))return;v.sent=rt.slice(),(a.width<z||a.height<I)&&(a.width=Math.max(a.width,z),a.height=Math.max(a.height,I)),e.viewport(0,0,z,I),e.activeTexture(e.TEXTURE0),A&&Me?A.held=E(A.back,Me.back.canvas,!0,Re):e.bindTexture(e.TEXTURE_2D,A?.back.tex??Dt.back),e.activeTexture(e.TEXTURE1),A&&Me?.front&&Ne?E(A.front,Me.front.canvas,!1):e.bindTexture(e.TEXTURE_2D,Ne&&A?.front.tex||Dt.front),q&&Zt?([q.pic,q.was]=[q.was,q.pic],e.activeTexture(e.TEXTURE5),E(q.next,se.canvas,!0)):q&&(e.activeTexture(q.since?e.TEXTURE5:e.TEXTURE2),E(q.since?q.next:q.pic,se.canvas,!0)),ut?.since&&(Qe>=1?ge(ut):tt(ut,Qe,z,I)),e.activeTexture(e.TEXTURE2),e.bindTexture(e.TEXTURE_2D,ut?.pic.tex||Dt.back);let _t=fe||P?.tab||o.frame?oa():St;U!==_t&&(U=_t,e.useProgram(_t.program)),ja();let le=P&&!ze?.material?Math.max(0,P.blur??0)*Math.min(1,Math.max(.05,xt.frostEdge??1))*L:0,be=le>=at.sigma&&4*o.hx*o.hy*L*L>=at.area?Math.min(at.most,Math.floor(le/at.texel)):0,Ye=be>=2?Math.ceil(z/be)+1:0,je=be>=2?Math.ceil(I/be)+1:0;if(be>=2&&Va(Ye,je)){let p=1/(be*B.w),xe=1/(be*B.h);e.activeTexture(e.TEXTURE3),e.bindTexture(e.TEXTURE_2D,Dt.front),e.bindFramebuffer(e.FRAMEBUFFER,B.fbo),e.invalidateFramebuffer(e.FRAMEBUFFER,[e.COLOR_ATTACHMENT0]),e.viewport(0,0,Ye,je),e.uniform4f(U.frostPassAt,1,be,p,xe),e.drawArrays(e.TRIANGLES,0,3),e.bindFramebuffer(e.FRAMEBUFFER,null),e.viewport(0,0,z,I),e.bindTexture(e.TEXTURE_2D,B.tex),e.uniform4f(U.frostPassAt,2,be,p,xe),U.frostPassHeld=2}else U.frostPassHeld&&(e.uniform4f(U.frostPassAt,0,1,0,0),U.frostPassHeld=0);let Le=vt(o,L,z,I,et,!!ye?.halo);Le&&(e.enable(e.SCISSOR_TEST),e.scissor(Le.x,I-Le.y-Le.h,Le.w,Le.h)),e.drawArrays(e.TRIANGLES,0,3),t.ctx.clearRect(0,0,z,I),Le?(e.disable(e.SCISSOR_TEST),t.ctx.drawImage(a,Le.x,a.height-I+Le.y,Le.w,Le.h,Le.x,Le.y,Le.w,Le.h)):t.ctx.drawImage(a,0,a.height-I,z,I,0,0,z,I),t.drawn?.()},da=new Set,wa=t=>{let n=!1;for(let i of[...da])i(t)?n=!0:da.delete(i);return n},ya=!1,va=0,gt=t=>{let n=va?Math.min((t-va)/1e3,.03333333333333333):.016666666666666666;va=t,ya=wa(n),ya?requestAnimationFrame(gt):va=0},nn=()=>{ya||!da.size||(ya=!0,requestAnimationFrame(gt))},Ma=0,Sa=0,Sn=t=>{if(Ma=0,ma)return;let n=Sa?Math.min((t-Sa)/1e3,1/30):1/60;Sa=t;let i=mt.matches,l=we.active&&!i?1:0,m=we.mix;we.mix+=(l-we.mix)*Math.min(1,n*6),Math.abs(we.mix-l)<.002&&(we.mix=l);let c=we.moved||we.mix!==m;we.moved=!1;let o=we.mix!==l;Gt=na||o,wa(n)&&(o=Gt=!0);let v=Vt.on;if(!v&&nt.size){for(let h of nt.keys())h.near=void 0,h.dirty=!0;nt.clear()}let S=[],L=!1,z=!1,I=Et;Et=!1;for(let h of Ke){let P=h.step(n,i),X=Jt(h,n,i),A=P||X,Me=Ka(h,n,i),Ne=ga(h,n,i),_=Me||Ne;(A||_)&&(o=Gt=!0);let Re=v&&h.button===!0;Re&&h.visible!==Za.has(h)&&(I=!0);let He=Ae.delete(h);if(!h.visible)continue;let Xe=h.repaint===!0;if(h.around==="changed"){let Je=ue.get(h);Je&&L?z=!0:(h.around=void 0,Je&&(L=He=Je.due=!0))}if(A||_||h.dirty||Xe||c||He){let Je=!(A||_||h.dirty||Xe||c),Y=h.dirty;h.dirty=!1,h.repaint=!1;let q=!(A||_||Y||Xe);Re?S.push({v:h,refresh:Y,repaint:A||Y||Xe,kept:Je,lightOnly:q}):an(h,Y,A||Y||Xe,void 0,Je,q)}}if(v&&(S.length||I)){let h=new Map;for(let A of S)h.set(A.v,A.v.lens(A.refresh));let{changed:P,regrouped:X}=tn(h);for(let A of S)an(A.v,A.refresh,A.repaint||X.has(A.v),h.get(A.v),A.kept,A.lightOnly&&!P.has(A.v)&&!X.has(A.v));for(let A of P)A.visible&&!S.some(Me=>Me.v===A)&&an(A,!1,X.has(A),h.get(A))}if(sa&&(o=!0),sa=!1,o)for(let h of Z)h.busy=!0;if(Z.length=0,na=o,o)F();else{Ma||(Sa=0);let h=!1;for(let[P,X]of ue)X.busy&&(X.busy=!1,X.due=!0,X.at=0,P.repaint=!0,h=!0);h&&F()}(Ae.size||z)&&F()},F=()=>{!Ma&&!ma&&(Ma=requestAnimationFrame(Sn))},Ee=()=>{for(let t of Ke)t.dirty=!0;F()},Fe=120,oe={at:0,timer:0,boxes:new Set,beside:new Set},Mt=()=>{let t=Fe-(performance.now()-oe.at);if(t>1){oe.timer=window.setTimeout(Mt,t);return}oe.timer=0,oe.boxes.clear();let n=!1;for(let i of oe.beside)Ke.has(i)&&(i.around="changed",n=!0);oe.beside.clear(),n&&F()};window.addEventListener("scroll",t=>{let n=t.target instanceof Element?t.target:null;if(!(!n||!ue.size)){if(!oe.boxes.has(n)){oe.boxes.add(n);let i;for(let[l,m]of ue){if(!l.visible||!m.w||oe.beside.has(l)||n.contains(l.canvas))continue;i??=n.getBoundingClientRect();let c=l.canvas.getBoundingClientRect();i.right>c.left-m.reach&&i.left<c.right+m.reach&&i.bottom>c.top-m.reach&&i.top<c.bottom+m.reach&&(oe.beside.add(l),l.around="moving")}}oe.at=t.timeStamp,oe.timer||(oe.timer=window.setTimeout(Mt,Fe))}},{passive:!0,capture:!0}),window.addEventListener("pointermove",t=>{t.pointerType==="mouse"&&(we.x=t.clientX,we.y=t.clientY,we.active=!0,we.moved=!0,F())},{passive:!0}),document.documentElement.addEventListener("pointerleave",()=>{we.active=!1,we.moved=!0,F()}),window.addEventListener("pointerdown",t=>{if(!Te.on||t.button!==0||mt.matches||!(t.target instanceof Node)||Xn.has(t))return;let n=null,i=null;for(let c of Ke){let o=We(c);if(!(c.pull!==!0||!o||!o.contains(t.target)||o.matches(':disabled, [data-disabled], [aria-disabled="true"]'))){if(it.get(c)?.by)return;(!i||i.contains(o))&&(n=c,i=o)}}if(!n||!i)return;let l=ua(n);if(!l.moved){let c=getComputedStyle(i).translate;l.own=!c||c==="none"?null:c.split(" ")}let m=Ja(i,l);l.by={id:t.pointerId,x:t.clientX,y:t.clientY,nowX:t.clientX,nowY:t.clientY,cx:m.x,cy:m.y,lastX:m.x,lastY:m.y,size:Math.max(i.offsetWidth,i.offsetHeight)},l.driftX=l.driftY=0,n.held=!0,F()},{passive:!0,capture:!0}),window.addEventListener("pointermove",t=>{for(let n of it.values())n.by?.id===t.pointerId&&(n.by.nowX=t.clientX,n.by.nowY=t.clientY,F())},{passive:!0,capture:!0});let Ve=t=>{for(let[n,i]of it)i.by?.id===t.pointerId&&(Lt(n,i),F())};window.addEventListener("pointerup",Ve,{passive:!0,capture:!0}),window.addEventListener("pointercancel",Ve,{passive:!0,capture:!0});let lt=()=>{we.moved=!0,F()};window.addEventListener("pointermove",t=>{!ht.on||t.pointerId!==de.id||(de.x=t.clientX,de.y=t.clientY,de.over=t.target,lt())},{passive:!0,capture:!0}),window.addEventListener("pointerdown",t=>{!ht.on||t.button!==0||Xn.has(t)||(de.x=t.clientX,de.y=t.clientY,de.over=t.target,de.id=t.pointerId,lt())},{passive:!0,capture:!0});let Ft=t=>{if(t.pointerId===de.id){de.id=-1;for(let n of qe.values())n.press=!1;lt()}};window.addEventListener("pointerup",Ft,{passive:!0,capture:!0}),window.addEventListener("pointercancel",Ft,{passive:!0,capture:!0}),window.addEventListener("pointerdown",t=>{if(t.button!==0||Xn.has(t)||!(t.target instanceof Node))return;let n=t.target instanceof Element?t.target.closest(pa):null,i=n&&!n.matches('[data-disabled], [aria-disabled="true"]')?n:null,l=null,m=null;for(let o of Ke){let v=We(o);!v||v.matches(':disabled, [data-disabled], [aria-disabled="true"]')||(o.button===!0||!!o.flash?!(o.pressArea??v).contains(t.target):!i||o.choices===!1||!o.visible||!v.contains(i))||(!m||m.contains(v))&&(l=o,m=v)}let c=l&&Kt(l,t.clientX,t.clientY,l.button===!0||l.flash?void 0:i??void 0);c&&(c.by=t.pointerId)},{passive:!0,capture:!0});let Qt=t=>{for(let n of pt.values())n.by===t.pointerId&&(n.by=-1,F())};window.addEventListener("pointerup",Qt,{passive:!0,capture:!0}),window.addEventListener("pointercancel",Qt,{passive:!0,capture:!0});let ka=t=>{if(t.key!==" "&&t.key!=="Enter")return;let n=t.type==="keydown";if(n&&t.repeat)return;if(!n){for(let v of pt.values())v.key=!1;return F()}let i=document.activeElement;if(!i)return;let l=i.closest(pa),m=l&&!l.matches('[data-disabled], [aria-disabled="true"]')?l:null,c=null,o=null;for(let v of Ke){let S=We(v);if(!(!S||S.matches(':disabled, [data-disabled], [aria-disabled="true"]')))if(v.button===!0){if(!i.contains(v.canvas))continue;let L=Kt(v);L&&(L.key=!0)}else m&&v.choices!==!1&&v.visible&&S.contains(m)&&(!o||o.contains(S))&&(c=v,o=S)}if(c&&m){let v=m.getBoundingClientRect(),S=Kt(c,v.left+v.width/2,v.top+v.height/2,m);S&&(S.key=!0)}F()};window.addEventListener("keydown",ka,!0),window.addEventListener("keyup",ka,!0),window.addEventListener("focusout",()=>{for(let t of pt.values())t.key=!1;F()},!0);let Na=t=>{if(t.key!==" "&&t.key!=="Enter")return;let n=t.type==="keydown";if(n&&(!ht.on||t.repeat))return;let i=document.activeElement;for(let[l,m]of qe){let c=n&&!m.free&&!!i&&i.contains(l.canvas);c&&!m.key&&!m.press&&(m.x=m.bodyX,m.y=0),m.key=c}F()};return window.addEventListener("keydown",Na,!0),window.addEventListener("keyup",Na,!0),window.addEventListener("focusout",()=>{for(let t of qe.values())t.key=!1;F()},!0),new MutationObserver(Ee).observe(document.documentElement,{attributes:!0,attributeFilter:["class","data-theme","style"]}),new MutationObserver(Ee).observe(document.body,{attributes:!0,attributeFilter:["data-theme"],subtree:!0}),window.matchMedia("(prefers-color-scheme: dark)").addEventListener("change",Ee),window.addEventListener("resize",Ee,{passive:!0}),a.addEventListener("webglcontextlost",()=>{ma=!0;for(let t of Ke)t.lost(),t.ctx.clearRect(0,0,t.canvas.width,t.canvas.height);for(let[t,n]of it){let i=We(t);t.held=!1,i&&n.moved&&(i.style.translate=""),i&&n.scaled&&(i.style.scale="")}it.clear(),nn(),Bn=void 0}),{prepare:Ot,add:t=>{Ke.add(t),Et=!0,F()},remove:t=>{Ke.delete(t),qe.delete(t),pt.delete(t),t.button===!0&&(Et=!0,F()),nt.delete(t),Za.delete(t),t.near=void 0;let n=it.get(t);if(n){it.delete(t),t.held=!1;let m=We(t);m&&n.moved&&(m.style.translate=""),m&&n.scaled&&(m.style.scale="")}let i=ue.get(t);i&&(ue.delete(t),Ae.delete(t),clearTimeout(i.timer),e.deleteTexture(i.pic.tex),e.deleteTexture(i.was.tex),e.deleteTexture(i.next.tex));let l=D.get(t);l&&(D.delete(t),e.deleteTexture(l.back.tex),e.deleteTexture(l.front.tex))},wake:F,light:(t,n)=>{t.button===!0||n?.press?Kt(t,void 0,void 0,void 0,n?.on,n?.press===!0&&t.button!==!0,n?.brief):Kt(t,void 0,void 0,n?.on??We(t)??void 0,void 0,!1,n?.brief)},lit:t=>(pt.get(t)?.glow.x??0)>.004||(qe.get(t)?.glow.x??0)>.004,drive:t=>(da.add(t),ma?nn():F(),()=>{da.delete(t)}),resolveColor:R}}var Bn;function An(){return typeof window>"u"?null:(Bn===void 0&&(Bn=pr()),Bn)}var mn={frosted:.29,clear:.55,hold:.35,fade:.5},$n={dim:.35,busy:.25,frost:3},Bo={text:1.5,light:.5},qn={reading:.03,dim:.06,frost:1},qa=16,Ao=384,pn=(a,e,r)=>{let u=Math.min(1,Math.max(0,(r-a)/(e-a)));return u*u*(3-2*u)},Po=a=>pn(.1,.4,a.detail),Ct;function Go(a,e,r,u){Ct===void 0&&(Ct=document.createElement("canvas").getContext("2d",{willReadFrequently:!0}));let s=Math.max(2,Math.min(Ao,Math.round(e.w/r))),f=Math.max(2,Math.min(Ao,Math.round(e.h/r)));if(!Ct)return null;(Ct.canvas.width<s||Ct.canvas.height<f)&&(Ct.canvas.width=Math.max(Ct.canvas.width,s),Ct.canvas.height=Math.max(Ct.canvas.height,f)),Ct.fillStyle=u,Ct.fillRect(0,0,s,f),Ct.drawImage(a,e.x,e.y,e.w,e.h,0,0,s,f);let x;try{x=Ct.getImageData(0,0,s,f).data}catch{return null}let y=(N,$)=>{let Q=(Math.min(f-1,$)*s+Math.min(s-1,N))*4;return(.2126*x[Q]+.7152*x[Q+1]+.0722*x[Q+2])/255},w=0,g=0,d=0,b=0;for(let N=0;N<qa;N++)for(let $=0;$<qa;$++){let Q=Math.abs(Math.sin($*12.9898+N*78.233)*43758.5453)%1,ae=Math.abs(Math.sin($*39.3468+N*11.135)*43758.5453)%1,T=Math.floor(($+Q)/qa*s),k=Math.floor((N+ae)/qa*f),V=y(T,k);b+=Math.abs((y(T+1,k)+y(T+2,k))/2-V)+Math.abs((y(T,k+1)+y(T,k+2))/2-V),w+=V,g+=V*V,d+=V>=.6?1:0}let E=qa*qa,C=Math.min(2,Math.max(1,1/r)),G=w/E;return{luma:G,contrast:Math.min(1,2*Math.sqrt(Math.max(0,g/E-G*G))),bright:d/E,detail:Math.min(1,2*b*C/E)}}var Vn=a=>{let e=Po(a);return{dim:$n.dim*pn(.3,.75,Math.max(a.luma,2*a.bright))+$n.busy*e*pn(.03,.2,a.bright),frost:$n.frost*e}},Yn=(a,e)=>e==="light"?a.luma<.6||a.contrast>.32?"dark":"light":a.luma>.7&&a.contrast<.22?"light":"dark";function Do(a,e){let r=null,u=null,s=e?"dark":"light",f=e?1:0,x=0,y=w=>{if(!r)return!0;if(!a)return Object.keys(w).some(b=>Math.abs(w[b]-r[b])>qn.reading);let[g,d]=[Vn(r),Vn(w)];return Yn(w,s)!==Yn(r,s)||Math.abs(d.dim-g.dim)>=qn.dim||Math.abs(d.frost-g.frost)>=qn.frost};return{read:w=>y(w)?(r=w,!0):!1,step:(w,g)=>{if(!r)return!1;let d=!u,b=!1;if(!u||g)u=r;else if(u!==r){let E=1-Math.exp(-Math.min(w,.1)/(a?mn.clear:mn.frosted)),C={...u};for(let G of Object.keys(C))C[G]+=(r[G]-C[G])*E;b=Object.keys(C).some(G=>Math.abs(C[G]-r[G])>.004),u=b?C:r}if(a){let E=Yn(r,s);x=E===s?0:x+w,E!==s&&(d||g||x>=mn.hold)&&(s=E,x=0);let C=s==="dark"?1:0;f=d||g?C:f<C?Math.min(C,f+w/mn.fade):Math.max(C,f-w/mn.fade),b||=f!==C||x>0}return b},tone:()=>a&&r?s:null,apply:(w,g=null)=>{if(!u)return;let d=Po(u);if(a){let C=Vn(u);w.frost=Math.max(w.frost??0,Math.round(C.frost/1.5)*1.5);let G=g?g==="light"?1:0:f;w.dim=C.dim*G*G*(3-2*G);return}let b=Math.round(d*12)/64;w.lift=w.lift*(1-b)+((g?g==="light":e)?0:b),w.gain*=1-b,w.curve*=1-b,w.saturation*=1-b;let E=u.luma*(1-d)*(1-pn(.1,.4,u.contrast));w.shadow={...w.shadow,alpha:Math.min(1,w.shadow.alpha*(1+Bo.text*d)*(1-Bo.light*pn(.6,.95,E)))}}}}var gr=oo(null);function Oo(a,e="liquid"){let r=ro(gr);return a??r??e}var aa={frost:10,light:{gamma:1.4,lift:128/255,gain:.55,curve:.06,saturation:1.2,shine:.198,sheen:.099,hairline:.38,hairlineCap:.3},dark:{gamma:.8,lift:30/255,gain:.83,curve:.405,saturation:1.3,shine:.275,sheen:.0825,hairline:.46,hairlineCap:0},shadow:{control:{y:7,sigma:2.2,alpha:.012},panel:{y:8,sigma:12,alpha:.06},floating:{y:8,sigma:24,alpha:.12},floatingDark:{y:8,sigma:24,alpha:.18}}},gn={bezel:.36,pull:1.3,split:.22,light:{shine:.165,sheen:.099,hairline:.34,hairlineCap:.3},dark:{shine:.22,sheen:.0825,hairline:.34,hairlineCap:0}};function Kn(a,e){if(e<.45)return null;let r=.2126*a[0]+.7152*a[1]+.0722*a[2];return r<.52?"light":r>.78?"dark":null}function No(a,e=1){let{shine:r,sheen:u,hairline:s,hairlineCap:f}=a?aa.dark:aa.light;return{shine:r,sheen:u,hairline:s,hairlineCap:f,body:e}}var jn={follow:1,shine:1.5,dark:{gain:.62,curve:.34}};function zo(a,e,r,u,s=!1,f=.5){let x=u?aa.dark:aa.light,y=Math.max(1,Math.min(e,r)),w=O((y-64)/96),{control:g,panel:d,floating:b,floatingDark:E}=aa.shadow,C=a==="hybrid",G=a==="clear",N=a==="frosted"?O(f)-.5:0,$=1-(u?.3:.5)*N;return{...N?{...x,lift:u?x.lift:O(x.lift*(1+.5*N)),gain:x.gain*$,curve:x.curve*$,saturation:x.saturation*(1-.4*N)}:x,...N?{frost:aa.frost*(1+.8*N)}:void 0,...G?{frost:0,lift:0,gain:1,curve:0,saturation:1,split:gn.split}:void 0,...C&&u?jn.dark:void 0,shine:x.shine*(C?jn.shine:1),...G?u?gn.dark:gn.light:void 0,dark:u,follow:C&&!u?jn.follow:void 0,...C&&u?{kitLight:.6,hairline:0}:void 0,bezel:Math.min(20,y*(G?gn.bezel:.25)),pull:Math.min(G?gn.pull:1,120/y),shadow:s?u?E:b:{y:Ue(g.y,d.y,w),sigma:Ue(g.sigma,d.sigma,w),alpha:Ue(g.alpha,d.alpha,w)}}}var Io=1.08,br=1.04,Uo=.08,xr=6,wr=.25,Wo=new WeakMap;var Ho=new WeakMap;var bn={tint:.85,blur:3,in:14,out:7,after:500},yr=200,Xo=.16,_o=.15,Pn={x:24,y:20},xn={amount:.5,in:30,out:5,even:4,back:12},Gn={after:120,apart:50},$o=0,qo=0;function vr(a,e){let r=()=>{let u=Math.max($o,qo+Gn.after)-performance.now();if(u>0)return a(window.setTimeout(r,u));$o=performance.now()+Gn.apart,a(0),e()};a(window.setTimeout(r,Gn.after))}var Jn=24,Qn=128,Mr=`
${Ro}
/* Layered, so a utility class on the host (absolute, fixed) still wins over relative. */
@layer components{:where([data-glass-host]){position:relative;isolation:isolate}}
/* Unlayered on purpose: once the glass draws, it must beat the host's own fill utilities. */
/* No grey flash on a tap: the glass answers the press itself. */
[data-glass-host],[data-glass-anchor]{-webkit-tap-highlight-color:transparent}
[data-glass-host][data-glass-ready]{background:transparent!important;border-color:transparent!important;box-shadow:none!important;-webkit-backdrop-filter:none!important;backdrop-filter:none!important}
/* Focus as an outline: the reset above clears box-shadow, focus rings included, and forced colors draws no shadows. Unlayered, so it beats a host's outline-none. */
[data-glass-host]:focus-visible{outline:2px solid #3291FF;outline-offset:2px}
@keyframes glass-marquee{to{transform:translateX(-50%)}}
[data-glass-marquee]{animation:glass-marquee var(--glass-marquee-duration,5s) linear infinite}
/* Swapped labels and icons rise from a soft blur; a check draws itself in. */
@keyframes glass-in{from{opacity:0;filter:blur(3px);transform:translateY(4px)}}
[data-glass-in]{animation:glass-in var(--glass-swap-time,.38s) var(--glass-swap-ease,cubic-bezier(.2,.8,.2,1)) both}
/* What a button says changes letter by letter, each letter out of a blur and the dark (GlassSwap). */
@keyframes glass-letter{from{opacity:0;filter:blur(10px) brightness(0)}}
[data-glass-letter]{animation:glass-letter var(--glass-letter-time,.4s) var(--glass-letter-ease,ease-out) both;animation-delay:calc(var(--glass-c,0) * .01s)}
@keyframes glass-draw{from{stroke-dashoffset:25}}
[data-glass-draw]{stroke-dasharray:25;animation:glass-draw .42s cubic-bezier(.65,0,.35,1) .12s both}
@keyframes glass-spin{to{transform:rotate(1turn)}}
[data-glass-spin]{animation:glass-spin .8s linear infinite}
[data-glass-ready] [data-glass-fallback]{visibility:hidden}
/* A hidden fallback stops moving too. Its marquee ran on unseen, on the main thread, and made the browser work out the page's layers again on every frame of anything else on the page. */
[data-glass-ready] [data-glass-fallback] [data-glass-marquee]{animation:none}
/* Reduced motion keeps what is not movement: a swap fades, a spinner breathes instead of turning. */
@keyframes glass-fade{from{opacity:0}}
@keyframes glass-breathe{50%{opacity:.35}}
@media (prefers-reduced-motion:reduce){[data-glass-marquee],[data-glass-draw]{animation:none}[data-glass-in],[data-glass-letter]{animation:glass-fade .15s ease-out both}[data-glass-spin]{animation:glass-breathe 1.6s ease-in-out infinite}}
`;function Sr(){return Ua("style",{href:"liquid-glass",precedence:"default",children:Mr})}function Vo({material:a="clear",droplet:e="none",tint:r,blur:u,backdrop:s,live:f=!1,slack:x=0,except:y,trigger:w,disabled:g=!1,swell:d=!0,flash:b=0,pulse:E,pulseHold:C,pull:G=!0,restHeight:N,optics:$,surface:Q,darkSurface:ae,look:T,floating:k=!1}){let V=Oo(Q==="clear"?void 0:Q),D=Q==="clear"?Q:V,se=a==="clear"&&D!=="liquid"?D:null,Z=se&&(ae??se),ue=se==="frosted"||se==="clear"?T:void 0,Ce=ue?.amount??.5,Ae=ue?.color??"",ie=!!ue?.adaptive,ve=!!ue,Pe=r??.6,pe=u??0,K=!se&&r===void 0&&u===void 0&&$?.dark?.tint===void 0,yt=qt(null),ce=qt(e);ce.current=e;let ne=Math.max(0,typeof x=="number"?x:x.x??0),ge=Math.max(0,typeof x=="number"?x:x.y??0),tt=typeof x=="object"&&!!x.fixedWidth,J=qt({tint:Pe,blur:pe,covers:K,optics:$,restHeight:N,surfaced:se,surfacedDark:Z,floating:k,amount:Ce,dye:Ae,adaptive:ie,squircle:ve});J.current={tint:Pe,blur:pe,covers:K,optics:$,restHeight:N,surfaced:se,surfacedDark:Z,floating:k,amount:Ce,dye:Ae,adaptive:ie,squircle:ve};let ot=qt(null);hn(()=>ot.current?.(),[e,Pe,pe,K,$,N,se,Z,k,Ce,Ae,ie,ve]);let Gt=qt(null),na=qt(C);na.current=C;let Dt=qt(null),Ba=qt(e);hn(()=>{let at=Ba.current;Ba.current=e,at!==e&&at!=="none"&&e!=="none"&&Dt.current?.()},[e]);let Aa=qt(E);return hn(()=>{Object.is(Aa.current,E)||(Aa.current=E,Gt.current?.())},[E]),hn(()=>{let at=yt.current,B=at?.parentElement,Va=at?.getContext("2d"),Se=g?null:An();if(!at||!B||!Va||!Se)return;let St=a==="clear",U=0,W=0,Ot=!1,oa=null,Ya=null,rt=[1,1,1],kt=[[1,1,1],[1,1,1]],ft=null,M=1,ja=null,Rt=!1,Ke,mt=1,ma=!1,Yt=!1,Nt=!1,ra=!1,jt=!1,R={canvas:document.createElement("canvas"),ctx:null,key:"",at:0,stale:!0,fill:"",size:"",lx:0,ly:0,sx:0,sy:0,pinned:[],painted:[],pins:[],rigid:!1,ex:0,ey:0,a:1,d:1,e:0,f:0,box:{left:0,top:0,right:0,bottom:0},read:"",scrolled:!1,timer:0,near:void 0},we={x:0,v:0},de={x:0,v:0},qe={x:0,v:0},sa={x:1,v:0},We={x:0,v:0},ke=[],Pa=[],Dn=(F,Ee,Fe,oe)=>{let Mt=`${Ee.toFixed(1)}|${Fe.toFixed(3)}|${oe.toFixed(3)}`;if(Pa[F]===Mt)return;Pa[F]=Mt;let Ve=ke[F].el.style;Ve.setProperty("--glass-drop-x",`${Ee.toFixed(1)}px`),Ve.setProperty("--glass-drop-size",Fe.toFixed(3)),Ve.setProperty("--glass-drop-out",oe.toFixed(3))},Ka=0,pa=0,pt=0,ia=0,Kt=[],ga=0,la=0,it=0,ua=!1,Ja=()=>{ua=!1,ra?(de.v+=Pn.x,qe.v+=Pn.y):it=Xo},Lt=0,Jt=0,Ga="",Qa="",ba="",xa=0,yn=F=>{Ga!==F&&(Ga=F,F?B.style.setProperty("--glass-bend",F):B.style.removeProperty("--glass-bend"))},Ht=()=>1+2*xr/Math.max(U,1),zt=0,Xt=null,nt=0,Za=F=>{F||Xt===null?(clearTimeout(nt),nt=0,Xt===null&&(zt=F?1:0),Xt!==(F?1:0)&&(F||Xt!==null)&&(he.dirty=!0),Xt=F?1:0,F&&Se.wake()):Xt&&!nt&&(nt=window.setTimeout(()=>{nt=0,Xt=0,Se.wake()},bn.after))},Et=null,vn="",Da=0,en=0,tn=!1,Oa=F=>{clearTimeout(en);let Ee=performance.now(),Fe=Da+yr-Ee;if(Fe>0){en=window.setTimeout(()=>Oa(F),Fe);return}Da=Ee;let oe=Et&&Go(R.canvas,{x:F.x,y:F.y,w:U*F.a,h:W*F.d},F.a,R.fill);!oe||!Et?.read(oe)||(tn=!0,he.dirty=!0,Se.wake())},Mn=()=>{let F=Ke&&Kn(Ke.color,Ke.alpha),Ee=F?F==="light"?"dark":"light":Et?.tone()??(Rt?"dark":"light");B.dataset.glassTone!==Ee&&(B.dataset.glassTone=Ee)},he={canvas:at,ctx:Va,dirty:!0,visible:!1,button:d,flash:b,pull:G&&d,grow:1,step:(F,Ee)=>{let Fe=Xt??0,oe=zt!==Fe;oe&&(zt+=(Fe-zt)*Math.min(1,F*(Fe?bn.in:bn.out)),(Ee||Math.abs(Fe-zt)<.004)&&(zt=Fe,he.dirty=!0));let Mt=!!Et?.step(F,Ee);if(Et&&(Mt||tn)&&(Mn(),he.dirty=!0),tn=Mt,Ee){we.x=de.x=qe.x=we.v=de.v=qe.v=0,We.x=Ot&&ce.current==="apart"?1:0,We.v=0;for(let S of Kt)S.x=We.x,S.v=0;return ga=We.x?0:1,Jt=ra?1:0,la=it=Lt=0,ua=!1,yn(""),sa.x=1,he.grow=1,mt!==1&&(he.dirty=!0),mt=1,!1}let Ve=la>0;la=Math.max(0,la-F);let lt=it>0;it=Math.max(0,it-F);let Ft=ra||Ve||lt?1:0,Qt=Nt||d&&he.held===!0||Ve,ka=Qt?Math.min(Io,Ht()):Ft?Math.min(br,Ht()):1,Na=Pt(we,Qt?1:0,Ut.press,F),t=Pt(de,Ft,Ut.hoverX,F),n=Pt(qe,Ft,Ut.hoverY,F),i=Pt(sa,ka,Ut.press,F),l=ce.current==="apart"&&he.visible&&!Nt,m=ke.length>0,c=Ot?Pt(We,l?1:0,m?l?Ut.budBody:Ut.budIn:l?Ut.dropletOut:Ut.dropletIn,F):!1;ia=m&&l?ia+F:0;for(let S=0;S<ke.length;S++){let L=l&&ia>=Wt.wait+(S?Wt.lead+(S-1)*Wt.stagger:0);(Pt(Kt[S]??={x:0,v:0},L?1:0,L?Ut.budOut:Ut.budIn,F)||l&&!L)&&(c=!0)}ga=O(ga+(l?-1:1)*F*12),ua&&(l||We.x<_o)&&Ja(),Lt=O(Lt+((Ve?1:0)-Lt)*Math.min(1,F*(Ve?xn.in:xn.out))),!Ve&&Lt<.004&&(Lt=0),Jt=O(Jt+(Ft-Jt)*Math.min(1,F*(Ft>Jt?xn.even:xn.back)));let o=Lt*xn.amount*2*Uo;yn(Lt?`${(1+o*(de.x-Jt)*W/Math.max(U,1)).toFixed(4)} ${(1+o*(qe.x-Jt)).toFixed(4)}`:""),he.grow=sa.x;let v=1-mt>.004;return mt=v?mt+(1-mt)*Math.min(1,F*14):1,Na||t||n||i||c||Ve||lt||ua||Lt>0||v||oe||Mt||St&&f&&he.visible},lens:F=>{if(F){U=B.offsetWidth,W=B.offsetHeight;let me=getComputedStyle(B),ct=le=>le.endsWith("%")?Math.min(U,W)*parseFloat(le)/100:parseFloat(le)||0,ye=ct(me.borderTopLeftRadius);oa=ye>=Math.min(U,W)/2-.5?null:ye;let re=[ye,ct(me.borderTopRightRadius),ct(me.borderBottomRightRadius),ct(me.borderBottomLeftRadius)];Ya=oa!==null&&re.some(le=>Math.abs(le-ye)>.01)?re:null;let _e=Ot,De=ce.current==="none"?[]:[...B.children].filter(le=>le.hasAttribute("data-glass-drop"));Ot=De.length>0;let Oe=De.length===1?De[0].dataset.glassDrop:"",et=Oe==="above"||Oe==="beside";ke=De.length>1||et?De.map(le=>({x:le.offsetLeft+B.clientLeft+le.offsetWidth/2-U/2,y:le.offsetTop+B.clientTop+le.offsetHeight/2-W/2,r:le.offsetWidth/2,el:le})).sort((le,be)=>le.x-be.x).slice(0,4):[],Pa.length=0,Ka=ke.length>1?Math.max(0,U/2-(ke[0].x-ke[0].r-Math.max(0,ke[1].x-ke[1].r-ke[0].x-ke[0].r))):0,pa=Oe==="above"?Math.max(0,-W/2-(ke[0].y-ke[0].r)):0,pt=Oe!=="beside"?0:ke[0].x<0?-Math.max(0,-U/2-(ke[0].x-ke[0].r)):Math.max(0,ke[0].x+ke[0].r-U/2),Ot!==_e&&Se.wake();let _t=Se.resolveColor(Fo(B.parentElement));if(rt=[_t[0],_t[1],_t[2]],St){let le=J.current.optics,be=.2126*rt[0]+.7152*rt[1]+.0722*rt[2],Ye=le?.tintColor||getComputedStyle(B).getPropertyValue("--glass-tint").trim()||(be>.5?"":le?.dark?.tintColor??""),je=Ye?Se.resolveColor(Ye):null,Le=je?[je[0],je[1],je[2]]:be>.5?[1,1,1]:[0,0,0];Rt=(.2126*Le[0]+.7152*Le[1]+.0722*Le[2]>.5?"light":"dark")==="dark";let{dye:xe,adaptive:H,surfaced:Be}=J.current,Ie=xe?Se.resolveColor(xe):null;Ke=Ie?{color:[Ie[0],Ie[1],Ie[2]],alpha:Ie[3]}:void 0;let $e=H?`${Be}:${Rt}`:"";$e!==vn&&(vn=$e,Et=$e?Do(Be==="clear",Rt):null,$e&&(R.stale=!0),Da=0),Mn(),kt=[Le,Le];let ee=Rt?{...le,...le?.dark}:le,st=ee?.borderColor&&(ee.borderAlpha??0)>0?Se.resolveColor(ee.borderColor):null;ft=st?[[st[0],st[1],st[2]],[st[0],st[1],st[2]]]:null,M=st?O((ee?.borderAlpha??0)*st[3]):1;let wt=(ee?.outlineAlpha??0)>0?Se.resolveColor(ee?.outlineColor||"#000000"):null;ja=wt?{color:[wt[0],wt[1],wt[2]],alpha:O((ee?.outlineAlpha??0)*wt[3])}:null,mt=1,Yt=!0}else{let le="glassReady"in B.dataset,be=B.style.transition;B.style.transition="none",le&&delete B.dataset.glassReady;let Ye=getComputedStyle(B),je=Se.resolveColor(Ye.backgroundColor),Le=Ye.borderTopStyle==="solid"&&parseFloat(Ye.borderTopWidth)||0,p=Se.resolveColor(Ye.borderTopColor),xe=Ye.backgroundImage!=="none"||Ye.borderTopStyle!=="solid"&&Ye.borderTopStyle!=="none";le&&(B.dataset.glassReady="",getComputedStyle(B).backgroundColor),B.style.transition=be;let H=Fa(rt,[je[0],je[1],je[2]],je[3]),Be=Le>0&&p[3]>.02?Fa(H,[p[0],p[1],p[2]],p[3]):null;ma=xe||je[3]<.02&&!Be;let Ie=Yt?Fa(kt[0],kt[1],mt):H,$e=Yt&&ft?Fa(ft[0],ft[1],mt):Be??H,ee=Yt&&(Ie.some((st,wt)=>Math.abs(st-H[wt])>.004)||!!ft!=!!Be);kt=[Ie,H],ft=Be?[$e,Be]:null,mt=ee?0:1,Yt=!0,ee&&Se.wake()}}if(U<2||W<2)return null;if(ma)return jt&&(jt=!1,delete B.dataset.glassReady),null;let Ee=O(we.x,-.12,1.15),Fe=Math.max(.5,sa.x),oe=Ue(1,Math.min(Io,Ht()),Ee)/Fe,Mt=W*Uo/Fe,Ve=ke.length>0,lt=Ot?O(We.x,0,Ve?1.2:1.06):0,Ft=Ve?Ka*lt:W*(1+wr)*lt,Qt=pa*(1-lt),ka=Math.abs(pt)*(1-lt),Na=Math.sign(pt),t=Math.max(1,J.current.restHeight??W),n=W/2*oe+Mt*qe.x,i=(U/2-W/2)*oe+Mt*Ue(de.x-qe.x,de.x*.5,It(0,.15,lt)),l=Ve?Math.ceil((ke[ke.length-1].x-(U/2-Ka))*Wt.overshoot)+2:0,m=Math.max(U/2*oe+Mt*de.x,!Ve&&lt>.001?i+n:0),c=he.pulled?.sx??1,o=he.pulled?.sy??1,v=xa>0?xa:c===1&&o===1?0:Math.max(U,W)<=Te.smallUntil?Te.smallStretchMax:Te.stretchMax,S=d?Math.ceil(_n(W)/4)+3:0,L=J.current.optics,z=(L?.shadow??1)>0,I=(d?34:34*.6)*Math.max(.05,L?.shadowSoftness??1)*1.5,h=((d?22:22*.5)*Math.max(0,L?.shadowOffset??1)*1.6+I)/$a,P=z&&(L?.shadowSoftness??1)>1?Math.ceil(t*I/$a)+8:0,X=L?.bendMode!=="bezel"?0:L.bendDepth===void 0?Math.min(.3*Math.min(U,W),36):O(L.bendDepth)*Math.min(U,W)/2,A=X>0?{depth:X,bend:(L?.refraction??2)*.5*X,zoom:L?.zoom,split:.2*Math.max(0,L?.dispersion??.6),shine:L?.rimShine}:void 0,Me=A&&A.bend<0?Math.ceil(-A.bend)+2:0,Ne=Rt?J.current.surfacedDark:J.current.surfaced,_=Ne&&Ne!=="liquid"?zo(Ne,U,t,Rt,J.current.floating,J.current.amount):void 0;_&&J.current.squircle&&(_.squircle=!0,_.tint=Ke,Et?.apply(_,Ke&&Kn(Ke.color,Ke.alpha)));let Re=_?Math.ceil(2.5*Math.max(aa.frost,_.frost??0,_.shadow.sigma))+2:0,He=!_&&L?.frame?No(Rt):void 0,Xe=He?tt?14:26:0,Je=me=>Math.max(8,Re,Xe,Math.ceil(m*(1+me)-U/2+2),S,l,P,Me,pt?Math.ceil(Math.abs(pt))+10:0),Y=me=>Math.max(10,Re,Xe,Math.ceil(n*(1+me)-W/2+2),S,Math.ceil(P/3),Me,pa?Math.ceil(pa)+10:0),q=Je(v),Zt=Y(v),ut=Math.max(_?Re+_.shadow.y:z?Math.round(t*Math.max(.8,h+.08)+4)+(P?8:0):Zt,Me),Qe=Zt+(ne>0||ge>0?(Jn-(Math.ceil(W)+Zt+ut)%Jn)%Jn:0),Ea=v?{x:q-Je(0),top:Zt-Y(0)}:void 0,Ze=ne>0&&!tt?(Qn-(Math.ceil(U)+2*q)%Qn)%Qn:0,fe=`${q+U/2}px ${Qe+W/2}px`,Ge=c===1&&o===1?"":`${(1/c).toFixed(6)} ${(1/o).toFixed(6)}`;(Ge!==Qa||Ge&&fe!==ba)&&(at.style.transformOrigin=ba=fe,at.style.scale=Qa=Ge);let Bt=B.getBoundingClientRect(),bt=O(we.x),ha=t/$a,za=Ue($a*.42,62,bt),on=oa===null?999:oa*(n/(W/2)),kn=Ya?Ya.map(me=>me*(n/(W/2))):void 0,{optics:j,covers:En}=J.current,ze=En||_?.kitLight!==void 0?zt:0,Tt=ze?Ue(J.current.tint,Math.max(J.current.tint,bn.tint),ze):J.current.tint,rn=ze?Ue(J.current.blur,Math.max(J.current.blur,bn.blur),ze):J.current.blur,xt=O(Rt?j?.dark?.tint??Tt:Tt);_?.kitLight!==void 0&&(_.kitLight=xt);let sn=Math.max(O(j?.light??1,0,3),1e-4),Tn=W*.34*o*It(0,.15,lt)*(1-It(.8,1,lt)),ln=Math.hypot(n*o,Ft*oe*c/2)-n*o,un=Ve?ke.flatMap((me,ct)=>{let ye=Math.min(Kt[ct]?.x??0,1+Wt.overshoot),re=Ue(Wt.seed,1,It(0,Math.min(1,Wt.grown+ct*Wt.grownStep),ye)),_e=Ue(Ue(ke[0].x,me.x,O(Wt.from)),me.x,ye);if(Dn(ct,_e-me.x,re,O(ye)),ye<=.001)return[];let De=t*Wt.softness*It(0,.15,ye)*(1-It(.8,1,ye));return[{x:_e,y:me.y+Qt/2,r:me.r*re,k:De*(1-.6*ga)}]}):void 0;return{left:-q-B.clientLeft,top:-Qe-B.clientTop,width:U+2*q+Ze,height:W+Qe+ut,room:Ea,unit:ha,cx:q+U/2,cy:Qe+W/2-Qt/2,hx:((U/2-Ft/2)*oe+Mt*de.x)*c+ka/2,hy:n*o+Qt/2,radius:on,corners:kn,bodyX:-Ft/2*oe*c+Na*ka/2,droplets:un,droplet:!Ve&&lt>.001?{x:i*c,r:n*o,k:Ue(Tn,Math.min(Tn,4*ln),ga)}:void 0,bevel:(oa===null?za:Math.min(za,on/ha*1.2))*Math.max(.05,j?.bevel??1),band:oa===null||Ot?void 0:za*.35*Math.max(.05,j?.bendDepth??1),face:_,frame:He,shadow:.12*Ue(.55,1,bt)*Math.max(0,j?.shadow??1)/sn,shadowSoftness:34*Ue(.6,1,bt)*Math.max(.05,j?.shadowSoftness??1),shadowOffset:22*Ue(.5,1,bt)*Math.max(0,j?.shadowOffset??1),shadowFlush:j?.shadowFlush,strength:sn,tune:j&&{rim:j.rim,rimWidth:j.rimWidth,fresnel:j.fresnel,inner:j.inner,reflection:j.reflection,caustic:j.caustic,mirror:j.mirror,bendCurve:j.bendCurve,bendDepth:j.bendDepth,saturation:j.saturation,frostEdge:j.frostEdge},color:Fa(kt[0],kt[1],mt),border:ft?Fa(ft[0],ft[1],mt):void 0,borderAlpha:St?M:void 0,borderWidth:St?j?.borderWidth:void 0,outline:St&&ja?{...ja,width:Math.max(0,j?.outlineWidth??1)}:void 0,surface:rt,edgeClear:.2,cursorLight:j?.cursorLight??!0,pointerLight:j?.pointerLight??!0,reflection:St?{height:t,live:f,paint:(me,ct)=>{let ye=B.getBoundingClientRect(),re={left:ye.left+(ye.width-U)/2-q,top:ye.top+(ye.height-W)/2-Qe,width:U+2*q+Ze,height:W+Qe+ut};So(me,(s?B.closest(s):null)??document.body,re,ct,{skip:_e=>_e===B||_e.hasAttribute("data-glass-skip")||!!y&&_e.matches(y),onStale:vt})}}:void 0,refraction:St?{paint:me=>{me.translate(q,Qe);let ct=Lo(rt),ye=ct!==R.fill;R.fill=ct,me.fillStyle=ct,me.fillRect(-q,-Qe,U+2*q+Ze,W+Qe+ut);let re=(s?B.closest(s):null)??document.body,_e=B.getBoundingClientRect(),De=_e.left+(_e.width-U)/2,Oe=_e.top+(_e.height-W)/2,et=me.canvas,_t=`${et.width}:${et.height}:${Math.round(De*2)}:${Math.round(Oe*2)}:${Math.round(scrollX)}:${Math.round(scrollY)}`,le=performance.now();R.ctx||(R.ctx=R.canvas.getContext("2d"));let be={left:De-q,top:Oe-Qe,right:De+U+q,bottom:Oe+W+ut},Ye=De-R.lx+scrollX-R.sx,je=Oe-R.ly+scrollY-R.sy,Le=R.pinned.filter(dt=>{let At=dt.getBoundingClientRect();return At.width>0&&At.height>0&&At.right>be.left&&At.left<be.right&&At.bottom>be.top&&At.top<be.bottom}),p=scrollX===R.sx&&scrollY===R.sy?Le.every(dt=>R.painted.includes(dt)):R.rigid&&!Le.length&&!R.pins.some(dt=>dt.right>Ye-q&&dt.left<Ye+U+q&&dt.bottom>je-Qe&&dt.top<je+W+ut),xe=!f&&p&&R.size===`${et.width}:${et.height}`&&Math.abs(Ye)<.05&&Math.abs(je)<.05,H=me.getTransform(),Be=_t!==R.key,Ie=!f&&R.ex+R.ey>0&&p&&H.a===R.a&&H.d===R.d&&Ye-q>R.box.left-.05&&je-Qe>R.box.top-.05&&Ye+U+q<R.box.right+.05&&je+W+ut<R.box.bottom+.05,$e=R.scrolled;R.scrolled=!1,R.near!==he.near&&(R.near=he.near,R.stale=!0);let ee=le-R.at>(f?12:120),st=xe&&$e,wt=!!R.ctx&&(R.stale||(Ie?ye:Be&&!xe||ee&&!st));if(clearTimeout(R.timer),R.timer=0,R.ctx&&wt){R.stale=!1,R.key=_t,R.at=le,R.size=`${et.width}:${et.height}`,R.lx=De,R.ly=Oe,R.sx=scrollX,R.sy=scrollY;let dt=f?0:ne,At=f?0:ge,cn=Math.round(dt*H.a),dn=Math.round(At*H.d);R.ex=cn,R.ey=dn,R.a=H.a,R.d=H.d,R.e=H.e,R.f=H.f,R.box={left:-q-dt,top:-Qe-At,right:U+q+dt,bottom:W+ut+At};let Yo={left:be.left-dt,top:be.top-At,right:be.right+dt,bottom:be.bottom+At};(R.canvas.width!==et.width+2*cn||R.canvas.height!==et.height+2*dn)&&(R.canvas.width=et.width+2*cn,R.canvas.height=et.height+2*dn);let Cn=R.ctx;Cn.setTransform(1,0,0,1,0,0),Cn.clearRect(0,0,R.canvas.width,R.canvas.height),Cn.setTransform(H.a,H.b,H.c,H.d,H.e+cn,H.f+dn);let Ia={pinned:[],touched:!1,loose:!1,text:!1,within:{left:De,top:Oe,right:De+U,bottom:Oe+W}};Hn(Cn,re,{origin:{left:De,top:Oe},region:Yo,pinnedIn:be,skip:Ta=>Ta===B||Ta.hasAttribute("data-glass-skip")||!!he.near?.includes(Ta)||!!y&&Ta.matches(y),onStale:()=>{R.stale=!0,he.dirty=!0,Se.wake()},found:Ia}),(J.current.covers||J.current.surfaced==="hybrid")&&Za(Ia.text),Et&&Oa({x:H.e+cn,y:H.f+dn,a:H.a,d:H.d}),R.pinned=Ia.pinned,R.rigid=!Ia.loose,R.painted=[],R.pins=[];for(let Ta of Ia.touched?Ia.pinned:[]){let $t=Ta.getBoundingClientRect();$t.width>0&&$t.height>0&&$t.right>be.left&&$t.left<be.right&&$t.bottom>be.top&&$t.top<be.bottom&&(R.painted.push(Ta),R.pins.push({left:$t.left-De,top:$t.top-Oe,right:$t.right-De,bottom:$t.bottom-Oe}))}}me.save(),me.setTransform(1,0,0,1,0,0);let fa=Ie&&!wt,Zn=fa?-Math.round(R.ex+R.a*Ye+R.e-H.e):-R.ex,eo=fa?-Math.round(R.ey+R.d*je+R.f-H.f):-R.ey;me.drawImage(R.canvas,Zn,eo),me.restore(),(fa?!xe||!$e&&le-R.at>Gn.after:st&&ee&&!wt)&&vr(dt=>R.timer=dt,()=>{R.stale=!0,he.repaint=!0,Se.wake()});let to=`${et.width}:${et.height}:${Zn}:${eo}`,ao=to!==R.read;return R.read=to,fa&&ao&&(qo=le),wt||ye||ao},refract:Ue(44,37,bt)*Math.max(0,j?.refraction??1),magnify:Math.max(0,j?.magnify??0),dispersion:Math.max(0,j?.dispersion??.12),blurCenter:Math.max(0,j?.clearBlur??.35),blurEdge:Math.max(0,j?.clearBlurEdge??2.2),frost:_?0:xt,blur:_?_.frost??aa.frost:rn,blurMix:j?.frostMix,radial:j?.bendMode==="radial"?.065*Math.max(0,j?.refraction??1):void 0,bezel:A}:void 0,screenX:Bt.left+Bt.width/2,screenY:Bt.top+Bt.height/2,scale:Bt.width/Math.max(U*c,.001)}},drawn:()=>{jt||(jt=!0,B.dataset.glassReady="")},lost:()=>{delete B.dataset.glassReady,he.grow=1}},ca=()=>B.matches(":disabled, [aria-disabled='true']"),vt=()=>{he.dirty=!0,Se.wake()};ot.current=vt,Dt.current=()=>{!d||B.matches(":disabled")||(Ot&&ce.current==="merged"&&We.x>=_o?ua=!0:Ja(),vt())},Gt.current=()=>{!d||B.matches(":disabled")||(ra&&(de.v+=Pn.x,qe.v+=Pn.y),la=Math.max(0,na.current??Xo),Se.light(he),vt())},Wo.set(B,()=>{Se.light(he),vt()}),Ho.set(B,(F,Ee,Fe)=>{xa!==Fe&&(he.dirty=!0),xa=Fe,he.pulled={x:0,y:0,sx:F,sy:Ee},he.repaint=!0,Se.wake()});let an=()=>{Wo.delete(B),Ho.delete(B)},da=()=>{!d||ca()||(Nt=!0,Se.wake())},wa=()=>{Nt=!1,Se.wake()},ya=F=>{!d||F.pointerType!=="mouse"||ca()||(ra=!0,vt())},va=()=>{Nt=!1,ra=!1,vt()},gt=(w?B.closest(w):null)??B;gt!==B&&(he.pressArea=gt),gt.addEventListener("pointerdown",da),gt.addEventListener("pointerup",wa),gt.addEventListener("pointercancel",wa),gt.addEventListener("pointerenter",ya),gt.addEventListener("pointerleave",va);let nn=new IntersectionObserver(([F])=>{he.visible=F.isIntersecting,vt()});nn.observe(B);let Ma=new ResizeObserver(vt);Ma.observe(B),B.addEventListener("glass-measure",vt);let Sa=new MutationObserver(vt);Sa.observe(B,{childList:!0,attributes:!0,attributeFilter:["class","disabled","aria-pressed","aria-checked","aria-selected","aria-expanded","data-state"]});let Sn=F=>{let Ee=F.target instanceof Element?F.target:null;if(!Ee)R.scrolled=!0;else if(Ee.contains(B))R.stale=!0;else{let Fe=Ee.getBoundingClientRect(),oe=at.getBoundingClientRect();if(!(Fe.right>oe.left&&Fe.left<oe.right&&Fe.bottom>oe.top&&Fe.top<oe.bottom))return}he.repaint=!0,Se.wake()};return St&&addEventListener("scroll",Sn,{passive:!0,capture:!0}),Se.add(he),()=>{Se.remove(he),clearTimeout(R.timer),clearTimeout(nt),clearTimeout(en),Va.clearRect(0,0,at.width,at.height),nn.disconnect(),Ma.disconnect(),B.removeEventListener("glass-measure",vt),Sa.disconnect(),removeEventListener("scroll",Sn,{capture:!0}),gt.removeEventListener("pointerdown",da),gt.removeEventListener("pointerup",wa),gt.removeEventListener("pointercancel",wa),gt.removeEventListener("pointerenter",ya),gt.removeEventListener("pointerleave",va),delete B.dataset.glassReady,delete B.dataset.glassTone,B.style.removeProperty("--glass-bend");for(let F of ke)for(let Ee of["--glass-drop-x","--glass-drop-size","--glass-drop-out"])F.el.style.removeProperty(Ee);at.style.scale="",ot.current=null,Gt.current=null,Dt.current=null,an()}},[a,s,f,ne,ge,tt,y,w,g,d,b,G]),so(On,{children:[Ua(Sr,{}),Ua("canvas",{ref:yt,"aria-hidden":!0,style:{position:"absolute",zIndex:-1,maxWidth:"none",pointerEvents:"none",width:0,height:0}})]})}var kr={bar:{surface:"frosted",floating:!0,swell:!1,except:".site-header",look:{amount:.3,color:"rgb(246 245 241 / .5)",adaptive:!0}},button:{material:"tinted",pull:!1,optics:{inner:.3,fresnel:.8,shadow:.8}},card:{surface:"clear",swell:!1,look:{color:"rgb(253 252 248 / .7)",adaptive:!0}}};La.amount=fn.amount=.55;var wn=new Map;function Er(){for(let a of wn.values())a.remove();wn.clear()}function Tr(){if(!An())return!1;for(let a of document.querySelectorAll("[data-glass]"))wn.has(a)||(a.dataset.glassHost="",wn.set(a,io(Vo,kr[a.dataset.glass],a)));return!0}window.QuotaClockGlass={start:Tr,clear:Er,tune:(a,e)=>wn.get(a)?.update(e)};})();
