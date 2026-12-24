/* Liquid Glass: github.com/bilalgursen/liquid-glass, MIT, (c) 2026 Bilal Abdullah Gursen; its frosted material: Glass HQ, unzoid, ktiays, MIT. Notices: glass-licenses.txt */
(()=>{var Hn=null,po=t=>{let e=Hn.at++;return Hn.cells[e]??=t()},sr=(t,e)=>!t||!e||t.length!==e.length||t.some((r,l)=>!Object.is(r,e[l])),Zt=t=>po(()=>({current:t}));var An=(t,e)=>{let r=po(()=>({effect:!0}));sr(r.deps,e)&&(r.deps=e,Hn.due.push(()=>{r.stop?.(),r.stop=t()??null}))};var go=t=>({value:t,Provider:({children:e})=>e}),bo=t=>t.value;var ba=Symbol("fragment"),En=(t,e,r)=>({type:t,props:e,key:r}),Ga=En;function Pa(t,e){if(t==null||typeof t!="object")return;if(Array.isArray(t))return t.forEach(f=>Pa(f,e));let{type:r,props:l}=t;if(r===ba)return Pa(l.children,e);if(typeof r=="function")return Pa(r(l),e);if(r==="style"){if(document.querySelector(`style[data-href="${l.href}"]`))return;let f=document.createElement("style");return f.dataset.href=l.href,f.textContent=l.children,document.head.prepend(f)}let i=document.createElement(r),{ref:h,style:g,children:y,...w}=l;for(let[f,s]of Object.entries(w))s!=null&&s!==!1&&i.setAttribute(f,s===!0?"true":s);Object.assign(i.style,g),h&&(h.current=i),e.prepend(i),Hn.nodes.push(i)}function $a(t,e,r){let l={cells:[],nodes:[],due:[],at:0};return l.draw=()=>{let i=Hn,h=!l.cells.length;Object.assign(l,{at:0,due:[]}),Hn=l;try{let g=t(e);h&&Pa(g,r)}finally{Hn=i}for(let g of l.due)g()},l.draw(),{update(i){e={...e,...i},l.draw()},remove(){for(let i of l.cells)i.effect&&i.stop?.();for(let i of l.nodes)i.remove()}}}var ir=["TopLeft","TopRight","BottomRight","BottomLeft"];function xo(t,e,r){let l=t.borderRadius;if(l&&!l.includes("%")&&!l.includes(" ")&&!l.includes("/"))return Math.min(parseFloat(l)||0,e/2,r/2);let i=t.borderTopLeftRadius;return!i.includes("%")&&!i.includes(" ")&&i===t.borderTopRightRadius&&i===t.borderBottomRightRadius&&i===t.borderBottomLeftRadius?Math.min(parseFloat(i)||0,e/2,r/2):ir.map(h=>{let[g="0",y=g]=t[`border${h}Radius`].split(" ");return{x:Math.max(0,Wn(g,e)),y:Math.max(0,Wn(y,r))}})}var Ro=t=>typeof t=="number"?t>0:t.some(e=>e.x>0&&e.y>0),lr=(t,e)=>typeof t=="number"?Math.max(0,t-e):t.map(r=>({x:Math.max(0,r.x-e),y:Math.max(0,r.y-e)})),ea=t=>!!t&&t!=="transparent"&&!/rgba\(.*,\s*0\)$/.test(t)&&!/\/\s*0\)$/.test(t);function Tn(t,e){let r=[],l=0,i=0;for(let h=0;h<t.length;h++){let g=t[h];g==="("?l++:g===")"?l--:g===e&&l===0&&(r.push(t.slice(i,h)),i=h+1)}return r.push(t.slice(i)),r.map(h=>h.trim()).filter(Boolean)}var Wn=(t,e)=>t.endsWith("%")?e*parseFloat(t)/100:parseFloat(t)||0;function Jn(t,e){if(!t)return e/2;let r=/^calc\(([-\d.]+)% ([+-]) ([\d.]+)px\)$/.exec(t);return r?e*Number(r[1])/100+(r[2]==="-"?-1:1)*Number(r[3]):/^-?[\d.]/.test(t)?Wn(t,e):t==="left"||t==="top"?0:t==="right"||t==="bottom"?e:e/2}function Ka(t,e,r){let[l,i,h,g]=Tn(t," ");return g?[l==="right"?e-Jn(i,e):Jn(i,e),h==="bottom"?r-Jn(g,r):Jn(g,r)]:((l==="top"||l==="bottom"||i==="left"||i==="right")&&([l,i]=[i,l]),[Jn(l,e),Jn(i,r)])}var wo=new WeakMap;function Zn(t,e=""){let r=wo.get(t);if(r&&r.key===e)return r.ok;let l=!1;try{let i=document.createElement("canvas");i.width=i.height=1;let h=i.getContext("2d",{willReadFrequently:!0});h&&(h.drawImage(t,0,0,1,1),h.getImageData(0,0,1,1),l=!0)}catch{}return wo.set(t,{key:e,ok:l}),l}var qa=new WeakMap;function Ja(t,e){if(t.complete)return t.naturalWidth>0;if(!e)return!1;let r=qa.get(t);if(!r){let l=r=new Set;qa.set(t,l),t.addEventListener("load",()=>{qa.delete(t),l.forEach(i=>i())},{once:!0})}return r.add(e),!1}var ur=t=>{try{let e=new URL(t,location.href);return e.protocol==="data:"||e.protocol==="blob:"||e.origin===location.origin}catch{return!1}},Da=new Map;function Lo(t){let e=Da.get(t);return e||(Da.size>200&&Da.clear(),e=new Image,ur(t)||(e.crossOrigin="anonymous"),e.decoding="async",e.src=t,Da.set(t,e)),e}function vo(t,e,r,l,i,h,g){let y=g.objectFit,w=i.w,f=i.h;if(y!=="fill"){let L=Math.min(i.w/r,i.h/l),C=y==="cover"?Math.max(i.w/r,i.h/l):y==="none"?1:y==="scale-down"?Math.min(1,L):L;w=r*C,f=l*C}let[s,m]=Ka(g.objectPosition,i.w-w,i.h-f),v=Ro(h)||w>i.w+.5||f>i.h+.5;v&&(t.save(),t.beginPath(),t.roundRect(i.x,i.y,i.w,i.h,h),t.clip()),t.drawImage(e,i.x+s,i.y+m,w,f),v&&t.restore()}var yo=new WeakMap,Mo=!1;function cr(t,e,r,l,i,h){if(Mo)return;let g=`${r}|${h}|${Math.round(l.w)}x${Math.round(l.h)}`,y=yo.get(e);if(!y||y.key!==g){let w=e.cloneNode(!0),f=[e,...e.querySelectorAll("*")],s=[w,...w.querySelectorAll("*")];f.forEach((v,L)=>{let C=getComputedStyle(v),D=s[L];D.removeAttribute("class"),D.style.fill=C.fill,D.style.stroke=C.stroke,D.style.animation="none"}),w.setAttribute("xmlns","http://www.w3.org/2000/svg"),w.setAttribute("width",String(l.w)),w.setAttribute("height",String(l.h)),w.style.color=r;let m=new Image;m.src=`data:image/svg+xml;charset=utf-8,${encodeURIComponent(new XMLSerializer().serializeToString(w))}`,y={key:g,image:m},yo.set(e,y)}Ja(y.image,i)&&(Zn(y.image)?t.drawImage(y.image,l.x,l.y,l.w,l.h):Mo=!0)}function So(t,e){let r=[];for(let l of t){let i=Tn(l," "),h=[];for(;i.length&&/^-?[\d.]+(%|px)$/.test(i[i.length-1]);)h.unshift(i.pop());if(!i.length)continue;let g=i.join(" ").replace(/currentcolor/gi,e);h.length||r.push({color:g,at:null,px:!1});for(let y of h)r.push({color:g,at:parseFloat(y),px:y.endsWith("px")})}return r.length>1?r:null}function Fo(t,e){let r=/^url\((['"]?)(.*)\1\)$/.exec(t);if(r)return{kind:"url",src:r[2]};let l=/^(repeating-)?(linear|radial)-gradient\(([\s\S]*)\)$/.exec(t);if(!l)return null;let i=!!l[1],h=Tn(l[3],","),g=h[0]??"",y=g.replace(/\bin\s+[\w-]+(\s+\w+\s+hue)?/i,"").trim(),w=y===""&&g!=="";if(l[2]==="linear"){let C=Math.PI,D="",W=w;if(/^to\s/.test(y)){let J=/top/.test(y)?"t":/bottom/.test(y)?"b":"",S=/left/.test(y)?"l":/right/.test(y)?"r":"";J&&S?D=J+S:C={t:0,r:Math.PI/2,b:Math.PI,l:Math.PI*1.5}[J||S]??Math.PI,W=!0}else if(/^-?[\d.]+(deg|grad|rad|turn)$/.test(y)){let J=parseFloat(y);C=y.endsWith("turn")?J*Math.PI*2:y.endsWith("grad")?J*Math.PI/200:y.endsWith("rad")?J:J*Math.PI/180,W=!0}let V=So(W?h.slice(1):h,e);return V&&{kind:"linear",repeating:i,stops:V,angle:C,corner:D}}let f=w||/^(circle|ellipse|closest-|farthest-|at\s|-?[\d.]+(px|%))/.test(y),[s="",m="center"]=f?y.split(/\s*\bat\s+/):[],v=s.match(/-?[\d.]+(px|%)/g)??[],L=So(f?h.slice(1):h,e);return L&&{kind:"radial",repeating:i,stops:L,circle:/circle/.test(s)||v.length===1,extent:/(closest|farthest)-(side|corner)/.exec(s)?.[0]??"farthest-corner",size:v,at:m}}var Oa=new Map;function dr(t){let e=t.backgroundImage,r=/currentcolor/i.test(e)?`${e}|${t.color}`:e,l=Oa.get(r);return l||(Oa.size>300&&Oa.clear(),l=Tn(e,",").map(i=>Fo(i,t.color)),Oa.set(r,l)),l}function Eo(t){let e=/^rgba?\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)/.exec(t);if(e)return`rgba(${e[1]}, ${e[2]}, ${e[3]}, 0)`;let r=/^([a-z-]+\([^/)]+?)\s*(\/[^)]*)?\)$/.exec(t);return r?`${r[1]} / 0)`:t}function ko(t,e,r,l=1){let i=t.map(s=>s.at===null?null:s.px?s.at/Math.max(e,1e-6):s.at/100);i[0]===null&&(i[0]=0),i[i.length-1]===null&&(i[i.length-1]=1);for(let s=1;s<i.length;s++){if(i[s]===null){let m=s;for(;i[m]===null;)m++;let v=i[s-1],L=Math.max(i[m],v);for(let C=s;C<m;C++)i[C]=v+(L-v)*(C-s+1)/(m-s+1)}i[s]=Math.max(i[s],i[s-1])}let h=[];t.forEach((s,m)=>{let v=i[m],L=t[m-1],C=t[m+1],D=!ea(s.color),W=D&&!!L&&ea(L.color),V=D&&!!C&&ea(C.color);W&&h.push([v,Eo(L.color)]),V&&h.push([v,Eo(C.color)]),!W&&!V&&h.push([v,s.color])});let g=h[0][0],y=h[h.length-1][0],w=y-g;if(r&&w>1e-4){let s=Math.floor(-g/w),m=Math.ceil((l-g)/w)-s;if(m>200)return null;let v=h;h=[];for(let L=s;L<s+m;L++)for(let[C,D]of v)h.push([C+L*w,D]);g+=s*w,y=g+m*w}let f=Math.max(y-g,.02/Math.max(e,1e-6));return{from:g,to:g+f,stops:h.map(([s,m])=>[Math.min(1,Math.max(0,(s-g)/f)),m])}}function Bo(t,e,r,l){if(e.kind==="linear"){let C=e.angle;if(e.corner){let N=Math.atan2(l,r);C={tr:N,br:Math.PI-N,bl:Math.PI+N,tl:-N}[e.corner]??N}let D=Math.sin(C),W=Math.cos(C),V=Math.abs(r*D)+Math.abs(l*W),J=ko(e.stops,V,e.repeating);if(!J)return;let S=N=>r/2+D*V*(N-.5),M=N=>l/2-W*V*(N-.5),_=t.createLinearGradient(S(J.from),M(J.from),S(J.to),M(J.to));for(let[N,oe]of J.stops)_.addColorStop(N,oe);t.fillStyle=_,t.fillRect(0,0,r,l);return}let[i,h]=Ka(e.at,r,l),g=[Math.abs(i),Math.abs(r-i)],y=[Math.abs(h),Math.abs(l-h)],w=e.extent.startsWith("closest")?Math.min:Math.max,f=w(...g),s=w(...y);if(e.size.length?(f=Wn(e.size[0],r),s=e.size[1]?Wn(e.size[1],l):f):e.circle?f=s=e.extent.endsWith("corner")?Math.hypot(f,s):w(f,s):e.extent.endsWith("corner")&&(f*=Math.SQRT2,s*=Math.SQRT2),f<.01||s<.01)return;let m=ko(e.stops,f,e.repeating,Math.hypot(Math.max(...g)/f,Math.max(...y)/s));if(!m)return;let v=Math.max(0,f*m.from),L=t.createRadialGradient(0,0,v,0,0,Math.max(f*m.to,v+.001));for(let[C,D]of m.stops)L.addColorStop(C,D);t.save(),t.translate(i,h),t.scale(1,s/f),t.fillStyle=L,t.fillRect(-i,-h*f/s,r,l*f/s),t.restore()}function hr(t,e,r,l,i){let h=dr(e),g=Tn(e.backgroundSize,","),y=Tn(e.backgroundPosition,","),w=Tn(e.backgroundRepeat,",");for(let f=h.length-1;f>=0;f--){let s=h[f];if(!s)continue;let m=null,v=r.w,L=r.h;if(s.kind==="url"){if(m=Lo(s.src),!Ja(m,i)||!Zn(m))continue;v=m.naturalWidth,L=m.naturalHeight}let C=g[f%g.length]??"auto";if(C==="cover"||C==="contain"){let fe=(C==="cover"?Math.max:Math.min)(r.w/v,r.h/L);v*=fe,L*=fe}else{let[fe="auto",de="auto"]=Tn(C," "),De=v/L;fe!=="auto"&&(v=Wn(fe,r.w)),de!=="auto"&&(L=Wn(de,r.h)),m&&fe!=="auto"&&de==="auto"&&(L=v/De),m&&fe==="auto"&&de!=="auto"&&(v=L*De)}if(!(v>=.5&&L>=.5))continue;let[D,W]=Ka(y[f%y.length]??"0% 0%",r.w-v,r.h-L),V=w[f%w.length]??"repeat",[J,S=J]=V.split(" "),M=V!=="repeat-y"&&J!=="no-repeat",_=V!=="repeat-x"&&S!=="no-repeat",N=r.x+D,oe=r.y+W,Q=M?Math.floor((l.x-N)/v):0,ie=M?Math.floor((l.x+l.w-N-.01)/v):0,we=_?Math.floor((l.y-oe)/L):0,Ne=_?Math.floor((l.y+l.h-oe-.01)/L):0;if(!((ie-Q+1)*(Ne-we+1)>400))try{for(let fe=we;fe<=Ne;fe++)for(let de=Q;de<=ie;de++)t.save(),t.translate(N+de*v,oe+fe*L),m?t.drawImage(m,0,0,v,L):Bo(t,s,v,L),t.restore()}catch{t.restore()}}}function fr(t,e,r,l,i,h,g,y){let w=e.textContent??"",f=w.replace(/\s+/g," ").trim();if(!f)return;y.selectNodeContents(e);let s=[...y.getClientRects()].filter(S=>S.width>.5);if(!s.some(g))return;let m=r.textTransform;m==="uppercase"?f=f.toLocaleUpperCase(h):m==="lowercase"?f=f.toLocaleLowerCase(h):m==="capitalize"&&(f=f.replace(/(^|\s)(\S)/g,(S,M,_)=>M+_.toUpperCase()));let v=r.direction==="rtl";t.font=`${r.fontStyle} ${r.fontWeight} ${r.fontSize} ${r.fontFamily}`,"letterSpacing"in t&&(t.letterSpacing=r.letterSpacing==="normal"?"0px":r.letterSpacing),t.direction=v?"rtl":"ltr",t.textAlign="left",t.fillStyle=r.color,t.textBaseline="alphabetic";let L=t.measureText("Hg\u0130\u015F"),C=L.fontBoundingBoxAscent,D=L.fontBoundingBoxDescent,W=t.measureText(" ").width,V=f.split(" "),J=0;return s.forEach((S,M)=>{let _="";if(M===s.length-1)_=V.slice(J).join(" ");else for(;J<V.length;){let Q=_?`${_} ${V[J]}`:V[J];if(_&&t.measureText(Q).width>S.width+1)break;_=Q,J++}if(!_||!g(S))return;let N=M===0&&!v&&/^\s/.test(w)&&S.width-t.measureText(_).width>W*.5?W:0,oe=S.top-i+(S.height-(C+D))/2+C;t.fillText(_,S.left-l+N,oe)}),s}var kn;function mr(t,e,r,l){let i=t.getTransform(),h=i.a,g=i.d,y=Math.max(0,Math.floor(e.x*h+i.e)),w=Math.max(0,Math.floor(e.y*g+i.f)),f=Math.min(t.canvas.width,Math.ceil((e.x+e.w)*h+i.e))-y,s=Math.min(t.canvas.height,Math.ceil((e.y+e.h)*g+i.f))-w;if(f<1||s<1)return;let m=Math.ceil(l*h*3);kn??=document.createElement("canvas"),kn.width=f+2*m,kn.height=s+2*m;let v=kn.getContext("2d");v&&(v.imageSmoothingEnabled=!1,v.drawImage(t.canvas,y,w,f,s,m,m,f,s),v.drawImage(kn,m,m,1,s,0,m,m,s),v.drawImage(kn,m+f-1,m,1,s,m+f,m,m,s),v.drawImage(kn,0,m,f+2*m,1,0,0,f+2*m,m),v.drawImage(kn,0,m+s-1,f+2*m,1,0,m+s,f+2*m,m),t.save(),t.beginPath(),t.roundRect(e.x,e.y,e.w,e.h,r),t.clip(),t.setTransform(1,0,0,1,0,0),t.globalAlpha=1,t.clearRect(y,w,f,s),t.filter=`blur(${l*h}px)`,t.drawImage(kn,y-m,w-m),t.restore())}function pr(t,e){let r=t.maskImage||t.webkitMaskImage;if(!r||r==="none"||!r.includes("gradient(")||Tn(r,",").length!==1)return null;let l=t.maskSize||"auto",i=t.maskPosition||"0% 0%";if(l!=="auto"&&l!=="auto auto"||!/^(0%|0px) (0%|0px)$/.test(i))return null;let g=/gradient\(\s*(to\s+(left|right)\s*,|(90|270|-90)deg)/.test(r)?e.w:e.h,y=r.replace(/calc\(\s*(-?[\d.]+)%\s*([+-])\s*([\d.]+)px\s*\)/g,(f,s,m,v)=>`${g*Number(s)/100+(m==="-"?-1:1)*Number(v)}px`);if(y.includes("calc("))return null;let w=Fo(y,t.color);return w&&w.kind!=="url"?w:null}var gr=[],Va=0;function br(t,e,r,l){let i=t.getTransform(),h=Math.max(0,Math.floor(e.x*i.a+i.e)),g=Math.max(0,Math.floor(e.y*i.d+i.f)),y=Math.min(t.canvas.width,Math.ceil((e.x+e.w)*i.a+i.e))-h,w=Math.min(t.canvas.height,Math.ceil((e.y+e.h)*i.d+i.f))-g;if(y<1||w<1)return;let f=gr[Va]??=[document.createElement("canvas"),document.createElement("canvas")],s=f.map(L=>(L.width=y,L.height=w,L.getContext("2d"))),[m,v]=s;if(!m||!v)return void l();m.drawImage(t.canvas,h,g,y,w,0,0,y,w),t.save(),t.beginPath(),t.rect(e.x,e.y,e.w,e.h),t.clip(),Va++;try{l()}finally{Va--,t.restore()}v.drawImage(t.canvas,h,g,y,w,0,0,y,w);try{for(let[L,C]of[[m,"destination-out"],[v,"destination-in"]])L.globalCompositeOperation=C,L.setTransform(i.a,0,0,i.d,i.e-h+e.x*i.a,i.f-g+e.y*i.d),Bo(L,r,e.w,e.h),L.setTransform(1,0,0,1,0,0),L.globalCompositeOperation="source-over"}catch{return}t.save(),t.setTransform(1,0,0,1,0,0),t.globalAlpha=1,t.filter="none",t.clearRect(h,g,y,w),t.drawImage(f[0],h,g),t.globalCompositeOperation="lighter",t.drawImage(f[1],h,g),t.restore()}function xr(t,e){let r=t.position!=="static",l=(r||e)&&t.zIndex!=="auto"&&parseInt(t.zIndex,10)||0;return l?[l<0?0:3,l]:[r||t.opacity!=="1"||t.transform!=="none"||t.filter!=="none"||t.isolation==="isolate"||(t.backdropFilter||"none")!=="none"?2:1,0]}function wr(t,e){if(!t||t==="none")return null;let r=/^path\((?:[a-z-]+\s*,\s*)?["'](.*)["']\)$/s.exec(t);if(r){let D=new Path2D;return D.addPath(new Path2D(r[1]),new DOMMatrix().translate(e.x,e.y)),D}let l=/^inset\((.*)\)$/s.exec(t);if(!l)return null;let[i,h=""]=l[1].split(/\s+round\s+/),g=(D,W)=>D.endsWith("%")?parseFloat(D)/100*W:parseFloat(D)||0,y=i.trim().split(/\s+/),w=g(y[0],e.h),f=g(y[1]??y[0],e.w),s=g(y[2]??y[0],e.h),m=g(y[3]??y[1]??y[0],e.w),v=Math.max(0,e.w-m-f),L=Math.max(0,e.h-w-s),C=new Path2D;return C.roundRect(e.x+m,e.y+w,v,L,Math.min(h?g(h.trim().split(/\s+/)[0],Math.min(v,L)):0,v/2,L/2)),C}var vr=["Top","Right","Bottom","Left"],Qn=(t,e)=>[2*t[0]-e[0],2*t[1]-e[1]],To=t=>t.width<=0||t.height<=0||t.width<=1&&t.height<=1,Ya;function yr(t){if(Ya?.of===t)return Ya.is;let e;try{e=Intl.getCanonicalLocales(t)[0]}catch{}return Ya={of:t,is:e},e}var Co=4;function Ao(t){let e=(ja??=document.createElement("canvas")).getContext("2d");if(!e)return!1;ja.width=ja.height=1;let r=t.getBoundingClientRect(),l={pinned:[],touched:!1,loose:!1,text:!1,within:r};return ta(e,document.body,{origin:r,region:r,skip:i=>i===t||i.hasAttribute("data-glass-skip"),found:l}),l.text}var ja;function ta(t,e,r){let{origin:l,region:i,pinnedIn:h,skip:g,onStale:y,cacheKey:w=document.documentElement.className,found:f}=r,s=l.left,m=l.top,v=[],L=S=>!i||S.right>i.left&&S.left<i.right&&S.bottom>i.top&&S.top<i.bottom,C=yr(document.documentElement.lang),D=document.createRange(),W=(S,M,_=!1,N=getComputedStyle(S),oe)=>{if(g?.(S))return;let Q=N.display;if(Q==="none"||N.visibility==="hidden")return;let ie=M*Number(N.opacity);if(ie<.01)return;let we=_||S===e?"":N.position;if(we==="fixed"||we==="sticky"){v.push({element:S,opacity:M}),f?.pinned.push(S);return}let Ne=()=>{let Me=/flex|grid/.test(Q),le=[];if(N.contentVisibility==="hidden")return;let Tt=S instanceof HTMLDetailsElement&&!S.open?S.querySelector(":scope > summary"):void 0;for(let ae of S.childNodes){if(Tt!==void 0&&ae!==Tt)continue;if(!(ae instanceof Element)){le.push({node:ae,childStyle:null,layer:1,z:0});continue}let Z=getComputedStyle(ae),me,He=Z.position;if(He!=="fixed"&&He!=="sticky"&&Z.display!=="contents"&&(me=ae.getBoundingClientRect(),To(me)||!L(me)))continue;let[re,$e]=xr(Z,Me);le.push({node:ae,childStyle:Z,layer:re,z:$e,rect:me})}le.sort((ae,Z)=>ae.layer-Z.layer||ae.z-Z.z);for(let{node:ae,childStyle:Z,rect:me}of le)if(Z)W(ae,ie,!1,Z,me);else if(ae.nodeType===Node.TEXT_NODE){t.globalAlpha=ie;let He=fr(t,ae,N,s,m,C,L,D),re=f?.within;re&&!f.text&&He&&ea(N.color)&&(f.text=He.some($e=>Math.min($e.right,re.right)-Math.max($e.left,re.left)>Co&&Math.min($e.bottom,re.bottom)-Math.max($e.top,re.top)>Co))}};if(Q==="contents"){Ne();return}let fe=oe??S.getBoundingClientRect();if(To(fe)||!L(fe))return;if(f){if(_)f.touched=!0;else if(!f.loose){let Me=S.style;f.loose=N.animationName!=="none"||N.backgroundImage!=="none"&&N.backgroundAttachment.includes("fixed")||!!Me&&!!(Me.transform||Me.translate||Me.rotate||Me.scale)}}let de={x:fe.left-s,y:fe.top-m,w:fe.width,h:fe.height},De=wr(N.clipPath,de);De&&(t.save(),t.clip(De));try{let Me=pr(N,de);Me?br(t,de,Me,()=>J(S,N,fe,de,ie,Ne,Q==="inline")):J(S,N,fe,de,ie,Ne,Q==="inline")}finally{De&&t.restore()}},V=(S,M,_)=>{let N=S.backgroundClip!=="text",oe=N?S.backgroundColor:"";if(N&&ea(oe)&&(t.beginPath(),t.roundRect(M.x,M.y,M.w,M.h,_()),t.fillStyle=oe,t.fill()),N&&S.backgroundImage!=="none"){let Q={...M};i&&(Q.x=Math.max(M.x,i.left-s),Q.y=Math.max(M.y,i.top-m),Q.w=Math.min(M.x+M.w,i.right-s)-Q.x,Q.h=Math.min(M.y+M.h,i.bottom-m)-Q.y);let ie=S.backgroundAttachment.includes("fixed")?{x:-s,y:-m,w:innerWidth,h:innerHeight}:M;t.save(),t.beginPath(),t.roundRect(M.x,M.y,M.w,M.h,_()),t.clip(),hr(t,S,ie,Q,y),t.restore()}if(S.borderWidth!=="0px"){let Q=vr.map(le=>({width:parseFloat(S[`border${le}Width`])||0,line:S[`border${le}Style`],color:S[`border${le}Color`]})),[ie,we,Ne,fe]=Q.map(le=>le.width),de=Q.every(le=>le.width===ie&&le.line===Q[0].line&&le.color===Q[0].color),De=[[M.x,M.y],[M.x+M.w,M.y],[M.x+M.w,M.y+M.h],[M.x,M.y+M.h]],Me=[[M.x+fe,M.y+ie],[M.x+M.w-we,M.y+ie],[M.x+M.w-we,M.y+M.h-Ne],[M.x+fe,M.y+M.h-Ne]];Q.forEach(({width:le,line:Tt,color:ae},Z)=>{if(!(!(le>0)||Tt==="none"||!ea(ae)||de&&Z>0)){if(t.save(),t.beginPath(),de)t.roundRect(M.x+le/2,M.y+le/2,M.w-le,M.h-le,lr(_(),le/2));else{let[me,He,re,$e]=[De[Z],De[(Z+1)%4],Me[(Z+1)%4],Me[Z]];Ro(_())&&(t.roundRect(M.x,M.y,M.w,M.h,_()),t.clip(),t.beginPath());for(let[Bt,vn]of[Qn(me,$e),Qn(He,re),Qn(re,He),Qn($e,me)])t.lineTo(Bt,vn);t.clip(),t.beginPath();let mt=[(me[0]+$e[0])/2,(me[1]+$e[1])/2],tn=[(He[0]+re[0])/2,(He[1]+re[1])/2];t.moveTo(...Qn(mt,tn)),t.lineTo(...Qn(tn,mt))}t.lineWidth=le,t.strokeStyle=ae,t.setLineDash(Tt==="dashed"?[4,3]:[]),t.stroke(),t.restore()}})}},J=(S,M,_,N,oe,Q,ie)=>{let we,Ne=()=>we??=xo(M,_.width,_.height),fe=/blur\(([\d.]+)px\)/.exec(M.backdropFilter);fe&&mr(t,N,Ne(),Number(fe[1])),t.globalAlpha=oe;let de=ie?S.getClientRects():void 0;if(de&&de.length>1){let Me=(M.boxDecorationBreak||M.getPropertyValue("-webkit-box-decoration-break"))==="clone",le=M.direction==="rtl",Tt=0;for(let Z of de)Tt+=Z.width;let ae=0;for(let Z of de){let me={x:Z.left-s,y:Z.top-m,w:Z.width,h:Z.height};t.save(),t.beginPath(),t.rect(me.x,me.y,me.w,me.h),t.clip(),Me||(me.x-=le?Tt-ae-Z.width:ae,me.w=Tt),ae+=Z.width;let He;V(M,me,()=>He??=xo(M,me.w,me.h)),t.restore()}}else V(M,N,Ne);if(S instanceof SVGSVGElement){cr(t,S,M.color,N,y,w);return}if(S instanceof HTMLCanvasElement){S.width&&S.height&&Zn(S)&&t.drawImage(S,N.x,N.y,N.w,N.h);return}if(S instanceof HTMLImageElement){let Me=S.currentSrc||S.src;if(!Me)return;let le=S.complete&&S.naturalWidth&&Zn(S,Me)?S:Lo(Me);Ja(le,y)&&Zn(le,Me)&&vo(t,le,le.naturalWidth,le.naturalHeight,N,Ne(),M);return}if(S instanceof HTMLVideoElement){S.readyState>=2&&S.videoWidth&&Zn(S,S.currentSrc)&&vo(t,S,S.videoWidth,S.videoHeight,N,Ne(),M);return}let De=S!==e&&M.overflow!=="visible"&&S!==document.body&&S!==document.documentElement;De&&(t.save(),t.beginPath(),t.roundRect(N.x,N.y,N.w,N.h,Ne()),t.clip()),Q(),De&&t.restore()};W(e,1);for(let S=0;S<v.length;S++){if(h){let M=v[S].element.getBoundingClientRect();if(!(M.right>h.left&&M.left<h.right&&M.bottom>h.top&&M.top<h.bottom))continue}W(v[S].element,v[S].opacity,!0)}t.globalAlpha=1}function Na(t,e,r,l,i){ta(t,e,{...i,origin:r,region:{left:r.left-l,top:r.top-l,right:r.left+r.width+l,bottom:r.top+r.height+l}})}function ft(t,e,{omega:r,zeta:l},i){let h=t.x-e;if(l>.9995){let w=t.v+r*h,f=Math.exp(-r*i);t.x=e+(h+w*i)*f,t.v=(t.v-r*w*i)*f}else{let w=r*Math.sqrt(1-l*l),f=(t.v+l*r*h)/w,s=Math.exp(-l*r*i),m=Math.cos(w*i),v=Math.sin(w*i),L=(h*m+f*v)*s;t.x=e+L,t.v=s*w*(f*m-h*v)-l*r*L}let g=Math.max(1,Math.abs(e)),y=Math.abs(t.x-e)<5e-4*g&&Math.abs(t.v)<.005*g;return y&&(t.x=e,t.v=0),!y}var Xn={amount:3.55,stack:3,select:.45,selectReach:1.6,selectSpread:1.2,selectLeave:.5,reach:1.65,spread:3,hold:.2,riseSpeed:60,fadeSpeed:5.5,spreadSpeed:5,cover:.9,coverUntil:.1,coverFadeSpeed:10,halo:.35},xe={line:1,band:.7,depth:.58,fall:1,soft:1,gain:1.8,dim:.65,under:.08,underFull:.24,reach:.55,reachMin:24,reachMax:96,near:.25,mid:.35,far:.4,bounce:.6,tint:1,fade:600},xa={...Xn,reach:.7,spread:.7,riseSpeed:24,coverUntil:.5},Mr={hold:.05,riseSpeed:90,fadeSpeed:11,spreadSpeed:10},Po={...Xn,stack:3.5,hold:.5},_r={...xa,stack:Po.stack,hold:Po.hold},Nt={on:!0,strength:.3,strengthDark:.16,press:1,size:.9,sizeMin:36,sizeMax:180,rise:.24,riseBounce:.2,fade:.42},zt={press:{omega:16,zeta:.6},hoverX:{omega:17,zeta:.42},hoverY:{omega:12,zeta:.34},dropletOut:{omega:5,zeta:.72},dropletIn:{omega:13,zeta:.7},budBody:{omega:9,zeta:.6},budOut:{omega:10.8,zeta:.75},budIn:{omega:31.46,zeta:1},slide:{omega:14,zeta:.75},drag:{omega:40,zeta:.999}},Ue={on:!0,smallUntil:72,smallReach:4,smallReachPerPx:.15,reach:3,reachPerPx:.04,reachMax:10,resistance:.55,follow:.18,followPerPx:5e-4,release:.5,releaseBounce:.42,stretch:.5,stretchPerSpeed:7e-5,stretchPerDrift:5e-5,smallStretchMax:.2,stretchMax:.12,driftIn:12,driftOut:10},wn={on:!0,reach:1.2,reachMin:2,reachMax:6,light:.07,lightFade:1};function Za(t){return wn.on?Math.min(Math.max(wn.reach*t,wn.reachMin),Math.max(wn.reachMin,wn.reachMax)):0}var hn={wait:.117,lead:.05,stagger:.02,from:.5,seed:.35,grown:.55,grownStep:.05,overshoot:.06,softness:.26},Qa=new WeakSet;var No=`[data-glass-tempo=quick]{--glass-swap-time:.25s;--glass-swap-ease:cubic-bezier(0.23,1,0.32,1);--glass-letter-time:.25s;--glass-letter-ease:cubic-bezier(0.23,1,0.32,1)}
[data-glass-tempo=default]{--glass-swap-time:.38s;--glass-swap-ease:cubic-bezier(.2,.8,.2,1);--glass-letter-time:.4s;--glass-letter-ease:ease-out}`;function Go(t,e,r=.55){return e>0?Math.sign(t)*e*(1-1/(Math.abs(t)*r/e+1)):0}var pe=(t,e,r)=>t+(e-t)*r,U=(t,e=0,r=1)=>Math.max(e,Math.min(r,t)),dn=(t,e,r)=>{let l=U((r-t)/(e-t));return l*l*(3-2*l)},_n=(t,e,r)=>[pe(t[0],e[0],r),pe(t[1],e[1],r),pe(t[2],e[2],r)],Ia=t=>`rgb(${Math.round(t[0]*255)} ${Math.round(t[1]*255)} ${Math.round(t[2]*255)})`,Sr=t=>!!t&&t!=="transparent"&&!/rgba\(.*,\s*0\)$/.test(t)&&!/\/\s*0\)$/.test(t);function wa(t){for(let e=t;e;e=e.parentElement){let r=getComputedStyle(e).backgroundColor;if(Sr(r))return r}return getComputedStyle(document.documentElement).colorScheme.includes("dark")?"black":"white"}var na=120,Do=["uDrops[0]","uDrops[1]","uDrops[2]","uDrops[3]"],Er=`#version 300 es
in vec2 a;
void main() { gl_Position = vec4(a, 0.0, 1.0); }
`,kr=`#version 300 es
precision highp float;
uniform sampler2D uWas, uNext;
uniform vec4 uMix;
out vec4 o;
void main() {
  vec2 st = gl_FragCoord.xy / vec2(textureSize(uNext, 0)) + uMix.xy;
  o = mix(textureLod(uWas, st, 0.0), texelFetch(uNext, ivec2(gl_FragCoord.xy), 0), uMix.z);
}
`,Oo=`#version 300 es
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
`;function Tr(){let t=document.createElement("canvas"),e=t.getContext("webgl2",{alpha:!0,premultipliedAlpha:!0,antialias:!1,depth:!1,stencil:!1});if(!e)return null;let r=(n,a)=>{let u=e.createShader(n);return u?(e.shaderSource(u,a),e.compileShader(u),u):null},l=r(e.VERTEX_SHADER,Er),i=r(e.FRAGMENT_SHADER,Oo),h=e.createProgram();if(!l||!i||!h)return null;if(e.attachShader(h,l),e.attachShader(h,i),e.linkProgram(h),!e.getProgramParameter(h,e.LINK_STATUS)){for(let n of[l,i])e.getShaderParameter(n,e.COMPILE_STATUS)||console.warn("[liquid-glass] shader failed to compile",e.getShaderInfoLog(n));return null}e.useProgram(h),e.bindBuffer(e.ARRAY_BUFFER,e.createBuffer()),e.bufferData(e.ARRAY_BUFFER,new Float32Array([-1,-1,3,-1,-1,3]),e.STATIC_DRAW);let g=e.getAttribLocation(h,"a");e.enableVertexAttribArray(g),e.vertexAttribPointer(g,2,e.FLOAT,!1,0,0);let y=()=>{let n=document.createElement("canvas");return{canvas:n,ctx:n.getContext("2d")}},w=n=>{e.texParameteri(e.TEXTURE_2D,e.TEXTURE_WRAP_S,e.CLAMP_TO_EDGE),e.texParameteri(e.TEXTURE_2D,e.TEXTURE_WRAP_T,e.CLAMP_TO_EDGE),e.texParameteri(e.TEXTURE_2D,e.TEXTURE_MAG_FILTER,e.LINEAR),e.texParameteri(e.TEXTURE_2D,e.TEXTURE_MIN_FILTER,n?e.LINEAR_MIPMAP_LINEAR:e.LINEAR)},f=n=>{let a=e.createTexture();return e.bindTexture(e.TEXTURE_2D,a),e.texImage2D(e.TEXTURE_2D,0,e.RGBA,1,1,0,e.RGBA,e.UNSIGNED_BYTE,new Uint8Array(4)),w(n),n&&e.generateMipmap(e.TEXTURE_2D),a},s=y(),m=(n,a,u,c)=>n.tex&&n.w===a&&n.h===u?(e.bindTexture(e.TEXTURE_2D,n.tex),!1):(n.tex&&e.deleteTexture(n.tex),n.tex=e.createTexture(),e.bindTexture(e.TEXTURE_2D,n.tex),w(c),e.texStorage2D(e.TEXTURE_2D,c?Math.floor(Math.log2(Math.max(a,u)))+1:1,e.RGBA8,a,u),n.w=a,n.h=u,!0),v=(n,a,u,c)=>{let b=a.width,d=a.height;if(m(n,b,d,u)&&(c=null),c&&s.ctx){let o=Math.min(b,Math.max(s.canvas.width,c.w)),T=Math.min(d,Math.max(s.canvas.height,c.h));(s.canvas.width!==o||s.canvas.height!==T)&&(s.canvas.width=o,s.canvas.height=T),c={x:Math.min(c.x,b-o),y:Math.min(c.y,d-T),w:o,h:T};let R=s.ctx;R.globalCompositeOperation="copy",R.imageSmoothingEnabled=!1,R.drawImage(a,c.x,c.y,c.w,c.h,0,0,c.w,c.h),e.texSubImage2D(e.TEXTURE_2D,0,c.x,d-c.y-c.h,e.RGBA,e.UNSIGNED_BYTE,s.canvas)}else c=null,e.texSubImage2D(e.TEXTURE_2D,0,0,0,e.RGBA,e.UNSIGNED_BYTE,a);return u&&e.generateMipmap(e.TEXTURE_2D),c??null},L=y(),C=y();if(!L.ctx||!C.ctx)return null;let D=12,W=new Map,V=0,J=(n,a)=>{let u=y();return u.canvas.width=n,u.canvas.height=a,u},S=(n,a,u,c)=>{let b=`${n}x${a}|${u}x${c}`,d=W.get(b);if(!d){if(W.size>=D){let o="",T=1/0;for(let[A,$]of W)$.used<T&&([o,T]=[A,$.used]);let R=W.get(o);for(let A of R?[R.back,R.front]:[])A&&(A.canvas.width=A.canvas.height=0);W.delete(o)}W.set(b,d={back:J(n,a),front:null,used:0})}return u&&!d.front&&(d.front=J(u,c)),d.used=++V,d},M={most:2},_=(n,a)=>{let u=n.refraction;if(!u||n.blob?.material||U(u.blurMix??1)<1)return 0;let c=Math.max(0,u.blur??0)*Math.min(1,Math.max(.05,n.tune?.frostEdge??1))*a;return c>0?U(Math.floor(Math.log2(c*.8)-.5),0,M.most):0},N=new Map,oe=y();if(!oe.ctx)return null;let Q=[],ie=new Map,we=.5,Ne=new Set,fe=.25,de=2,De=document.createElement("canvas"),Me=De.getContext("2d",{willReadFrequently:!0}),le=n=>{if(!Me)return null;let a=Math.max(1,Math.round(n.width*fe)),u=Math.max(1,Math.round(n.height*fe));return(De.width<a||De.height<u)&&(De.width=Math.max(De.width,a),De.height=Math.max(De.height,u)),Me.globalCompositeOperation="copy",Me.imageSmoothingQuality="high",Me.drawImage(n,0,0,n.width,n.height,0,0,a,u),Me.getImageData(0,0,a,u).data},Tt=(n,a)=>{if(n.length!==a.length)return!0;for(let u=0;u<n.length;u++)if(Math.abs(n[u]-a[u])>de)return!0;return!1},ae,Z=()=>{if(ae!==void 0)return ae;ae=null;let n=r(e.FRAGMENT_SHADER,kr),a=e.createProgram(),u=e.createFramebuffer();return!n||!a||!u||(e.attachShader(a,l),e.attachShader(a,n),e.bindAttribLocation(a,g,"a"),e.linkProgram(a),!e.getProgramParameter(a,e.LINK_STATUS))?null:(e.useProgram(a),e.uniform1i(e.getUniformLocation(a,"uWas"),4),e.uniform1i(e.getUniformLocation(a,"uNext"),5),e.useProgram(H.program),ae={program:a,at:e.getUniformLocation(a,"uMix"),fbo:u,sure:!1})},me=n=>{[n.pic,n.next]=[n.next,n.pic],n.since=0},He=(n,a,u,c)=>{let b=Z();if(!b)return me(n);if(e.activeTexture(e.TEXTURE4),e.bindTexture(e.TEXTURE_2D,n.was.tex),e.activeTexture(e.TEXTURE5),e.bindTexture(e.TEXTURE_2D,n.next.tex),e.activeTexture(e.TEXTURE2),m(n.pic,n.w,n.h,!0),e.bindFramebuffer(e.FRAMEBUFFER,b.fbo),e.framebufferTexture2D(e.FRAMEBUFFER,e.COLOR_ATTACHMENT0,e.TEXTURE_2D,n.pic.tex,0),!b.sure&&(b.sure=!0,e.checkFramebufferStatus(e.FRAMEBUFFER)!==e.FRAMEBUFFER_COMPLETE))return e.bindFramebuffer(e.FRAMEBUFFER,null),ae=null,me(n);e.viewport(0,0,n.w,n.h),e.useProgram(b.program),e.uniform4f(b.at,n.dx,n.dy,a,0),e.drawArrays(e.TRIANGLES,0,3),e.bindFramebuffer(e.FRAMEBUFFER,null),e.useProgram(H.program),e.viewport(0,0,u,c),e.generateMipmap(e.TEXTURE_2D)},re=400,$e=2e3,mt=!1,tn=!1,Bt={back:f(!0),front:f(!1)};e.activeTexture(e.TEXTURE3),e.bindTexture(e.TEXTURE_2D,Bt.front),e.activeTexture(e.TEXTURE0);let vn=120,un={reach:48,after:600};e.pixelStorei(e.UNPACK_FLIP_Y_WEBGL,!0),e.pixelStorei(e.UNPACK_PREMULTIPLY_ALPHA_WEBGL,!0);let nt={area:15e4,sigma:5,texel:2.5,most:3},P={tex:null,fbo:null,w:0,h:0,broken:!1},nn=(n,a)=>{if(P.broken)return!1;if(P.tex&&P.w>=n&&P.h>=a)return!0;let u=Math.max(P.w,n),c=Math.max(P.h,a);return P.tex&&e.deleteTexture(P.tex),P.tex=e.createTexture(),e.activeTexture(e.TEXTURE3),e.bindTexture(e.TEXTURE_2D,P.tex),w(!1),e.texStorage2D(e.TEXTURE_2D,1,e.RGBA8,u,c),P.fbo??=e.createFramebuffer(),e.bindFramebuffer(e.FRAMEBUFFER,P.fbo),e.framebufferTexture2D(e.FRAMEBUFFER,e.COLOR_ATTACHMENT0,e.TEXTURE_2D,P.tex,0),P.broken=e.checkFramebufferStatus(e.FRAMEBUFFER)!==e.FRAMEBUFFER_COMPLETE,e.bindFramebuffer(e.FRAMEBUFFER,null),P.w=u,P.h=c,!P.broken},Fe=n=>(e.useProgram(n),e.uniform1i(e.getUniformLocation(n,"uBack"),0),e.uniform1i(e.getUniformLocation(n,"uFront"),1),e.uniform1i(e.getUniformLocation(n,"uAround"),2),e.uniform1i(e.getUniformLocation(n,"uFrostPic"),3),{program:n,at:new Map,held:new Map,frostPassAt:e.getUniformLocation(n,"uFrostPass"),frostPassHeld:0}),At=Fe(h),H=At,Y,qt=()=>{if(Y!==void 0)return;Y=null;let n=r(e.FRAGMENT_SHADER,Oo.replace(`
`,`
#define FACE
`)),a=e.createProgram();!n||!a||(e.attachShader(a,l),e.attachShader(a,n),e.bindAttribLocation(a,g,"a"),e.linkProgram(a),Y={started:a})},fn=()=>(qt(),Y?Y.ready?Y.ready:e.getProgramParameter(Y.started,e.LINK_STATUS)?Y.ready=H=Fe(Y.started):(console.warn("[liquid-glass] the frosted surface failed to compile",e.getAttachedShaders(Y.started)?.map(n=>e.getShaderInfoLog(n)).join(" ")),Y=null,At):At),pt=n=>{let{at:a}=H;return a.has(n)||a.set(n,e.getUniformLocation(H.program,n)),a.get(n)??null},gt=[],Ct=[],bt=[],E=(n,a,u,c,b)=>{Ct.push(n),bt.push(u===void 0?1:c===void 0?2:b===void 0?3:4),gt.push(a,u??0,c??0,b??0)},mn=()=>{let{held:n}=H;for(let a=0;a<Ct.length;a++){let u=a*4,c=gt[u],b=gt[u+1],d=gt[u+2],o=gt[u+3],T=n.get(Ct[a]);if(T&&T[0]===c&&T[1]===b&&T[2]===d&&T[3]===o)continue;T?[T[0],T[1],T[2],T[3]]=[c,b,d,o]:n.set(Ct[a],T=[c,b,d,o]);let R=pt(Ct[a]);bt[a]===1?e.uniform1f(R,c):bt[a]===2?e.uniform2f(R,c,b):bt[a]===3?e.uniform3f(R,c,b,d):e.uniform4f(R,c,b,d,o)}},It=new WeakMap,tt=new Set,St=window.matchMedia("(prefers-reduced-motion: reduce)"),pn=!1,Kt=document.createElement("canvas");Kt.width=Kt.height=1;let Et=Kt.getContext("2d",{willReadFrequently:!0}),cn=/^(?:#[0-9a-f]{3,8}|(?:rgba?|hsla?|hwb|lab|lch|oklab|oklch|color)\([^()]*\)|black|white|transparent)$/i,an=new Map,F=n=>{if(!Et)return[1,1,1,1];let a=cn.test(n)&&!/currentcolor/i.test(n),u=a?an.get(n):void 0;if(u)return[u[0],u[1],u[2],u[3]];let c=document.createElement("span");c.style.color=n,document.body.appendChild(c);let b=getComputedStyle(c).color;c.remove(),Et.clearRect(0,0,1,1),Et.fillStyle=b,Et.fillRect(0,0,1,1);let[d,o,T,R]=Et.getImageData(0,0,1,1).data;return a&&(an.size>400&&an.clear(),an.set(n,[d/255,o/255,T/255,R/255])),[d/255,o/255,T/255,R/255]},Te={x:0,y:0,active:!1,moved:!1,mix:0},ge={x:0,y:0,over:null,id:-1},qe=new Map,on=!1,We=n=>n.canvas.parentElement,Be=n=>!!n.blob&&Math.abs(ge.x-(n.sx-n.bodyX+n.blob.x))<=n.blob.hx&&Math.abs(ge.y-(n.sy+n.blob.y))<=n.blob.hy,yn=(n,a)=>{if((Math.abs(ge.x-a.sx)>a.hx||Math.abs(ge.y-a.sy)>a.hy)&&!Be(a))return!1;if(a.free)return!0;let u=We(n);return!!u&&ge.over instanceof Node&&u.contains(ge.over)&&!u.matches(':disabled, [data-disabled], [aria-disabled="true"]')},$n=n=>{let a=We(n);for(let[u,c]of qe){let b=We(u);if(u!==n&&!c.free&&u.visible&&a&&b&&b!==a&&a.contains(b)&&yn(u,c))return!1}return!0},k=(n,a,u)=>{let c=qe.get(n);if(!c)return!1;let b=c.press||c.key,d=Nt.on&&b?Nt.press:0;if(u){let o=c.glow.x!==d;return c.glow.x=d,c.glow.v=0,o}return ft(c.glow,d,b?{omega:2*Math.PI/Math.max(Nt.rise,.01),zeta:U(1-Nt.riseBounce,.05,1)}:{omega:2*Math.PI/Math.max(Nt.fade,.01),zeta:1},a)},O=":is([role=option],[role=menuitem],[data-glass-item],[data-glass-pick])",B=new Map,X=(n,a=!1)=>{if(a)return{...X(n),...Mr};if(n<=0)return Xn;if(n>=1)return xa;let u={...Xn};for(let c of Object.keys(u))u[c]=pe(Xn[c],xa[c],n);return u},j=(n,a,u,c,b,d=!1,o=!1)=>{let T=We(n);if(!T)return null;let R=B.get(n);R||B.set(n,R={glow:{x:0,v:0},spread:{x:0,v:0},x:0,y:0,hold:0,level:0,small:0,height:0,by:-1,key:!1,choice:!1,halo:!1,brief:!1});let A=T.getBoundingClientRect();R.glow.x<.08&&(R.spread.x=R.spread.v=0),R.x=a===void 0?0:U(a-(A.left+A.width/2),-A.width/2,A.width/2),R.y=u===void 0?0:U(u-(A.top+A.height/2),-A.height/2,A.height/2),R.choice=!!c,R.halo=d,R.brief=o,R.height=(c??b??T).offsetHeight,R.small=c?0:1-dn(2,2.4,(b??T).offsetWidth/Math.max(R.height,1));let $=X(R.small,R.brief),q=n.button===!0?1:n.flash??1;return R.level=Math.min(Math.max(R.glow.x,0)+(c?$.select:q),$.stack*q),R.hold=$.hold,G(),R},Ee=(n,a,u)=>{let c=B.get(n);if(!c)return!1;if(u){let A=c.glow.x!==0;return c.glow.x=c.glow.v=c.spread.x=c.spread.v=c.hold=0,A}let b=c.by!==-1||c.key||c.hold>0,d=c.hold>0;c.hold=Math.max(0,c.hold-a);let o=X(c.small,c.brief),T=ft(c.glow,b?c.level:0,{omega:b?o.riseSpeed:o.fadeSpeed,zeta:1},a),R=ft(c.spread,b||c.glow.x>.004?1:0,{omega:o.spreadSpeed,zeta:1},a);return d||T||R&&c.glow.x>.004},ee=n=>{let a=B.get(n);if(!a||a.glow.x<=.004)return;let u=X(a.small,a.brief),c=Math.max(.5,n.grow??1),b=U(a.spread.x),d=a.choice?u.selectReach+u.selectSpread*b:u.reach+u.spread*b;return{x:a.x/c,y:a.y/c,r:a.height*d,amount:Math.max(0,a.glow.x)*u.amount,blob:1,halo:a.halo?{around:"body",amount:u.halo}:void 0}},he=new Map,ze=n=>{let a=he.get(n);return a||he.set(n,a={x:{x:0,v:0},y:{x:0,v:0},by:null,driftX:0,driftY:0,own:null,moved:"",scaled:""}),a},Rt=(n,a)=>{let u=n.getBoundingClientRect();return{x:u.left+u.width/2-a.x.x,y:u.top+u.height/2-a.y.x}},ke=(n,a)=>{a.by=null,n.held=!1},at=(n,a,u)=>{let c=he.get(n);if(!c&&n.grow===void 0)return!1;let b=We(n);if(!b)return!1;let d=c??ze(n);d.by&&(n.pull!==!0||!Ue.on)&&ke(n,d);let o=1,T=1,R=!1;if(u)d.x.x=d.x.v=d.y.x=d.y.v=d.driftX=d.driftY=0;else if(d.by||d.x.x!==0||d.y.x!==0||d.x.v!==0||d.y.v!==0||d.driftX!==0||d.driftY!==0){let Qe=Math.max(b.offsetWidth,1),ne=Math.max(b.offsetHeight,1),Xe=Math.max(Qe,ne),ot=Xe<=Ue.smallUntil,rt=0,wt=0,ue=d.by;if(ue){let je=Rt(b,d),sn=ot?ue.nowX-ue.x-(je.x-ue.cx):ue.nowX-U(ue.nowX,je.x-Qe/2,je.x+Qe/2),Xt=ot?ue.nowY-ue.y-(je.y-ue.cy):ue.nowY-U(ue.nowY,je.y-ne/2,je.y+ne/2),Fn=ot?Ue.smallReach+Ue.smallReachPerPx*Xe:Math.min(Ue.reachMax,Ue.reach+Ue.reachPerPx*Xe);rt=Go(sn,Fn,Ue.resistance),wt=Go(Xt,Fn,Ue.resistance),a>0&&(d.driftX+=((je.x-ue.lastX)/a-d.driftX)*Math.min(1,a*Ue.driftIn),d.driftY+=((je.y-ue.lastY)/a-d.driftY)*Math.min(1,a*Ue.driftIn)),ue.lastX=je.x,ue.lastY=je.y}else d.driftX=Math.abs(d.driftX)<1?0:d.driftX*Math.exp(-a*Ue.driftOut),d.driftY=Math.abs(d.driftY)<1?0:d.driftY*Math.exp(-a*Ue.driftOut);let se=ue?{omega:2*Math.PI/(Ue.follow+Ue.followPerPx*ue.size),zeta:1}:{omega:2*Math.PI/Ue.release,zeta:1-Ue.releaseBounce},Sn=ft(d.x,rt,se,a),Gt=ft(d.y,wt,se,a),vt=ot?Ue.smallStretchMax:Ue.stretchMax,In=(je,sn,Xt)=>Math.min(vt,Ue.stretch*Math.abs(je.x)/sn+Ue.stretchPerSpeed*Math.abs(je.v)+Ue.stretchPerDrift*Math.abs(Xt)),yt=In(d.x,Qe,d.driftX),Re=In(d.y,ne,d.driftY);o=(1+yt)/Math.sqrt(1+Re),T=(1+Re)/Math.sqrt(1+yt),R=!!ue||Sn||Gt||d.driftX!==0||d.driftY!==0}let A=Math.abs(d.x.x)>.01||Math.abs(d.y.x)>.01,$=`${d.x.x.toFixed(3)}px`,q=`${d.y.x.toFixed(3)}px`,p=A?d.own?`calc(${d.own[0]} + ${$}) calc(${d.own[1]??"0px"} + ${q})`:`${$} ${q}`:"",I=n.grow??1,te=Math.abs(o-1)<1e-4&&Math.abs(T-1)<1e-4,z=te?I===1?"":I.toFixed(4):`${(I*o).toFixed(5)} ${(I*T).toFixed(5)}`;(p!==d.moved||z!==d.scaled)&&(R=!0),p!==d.moved&&(b.style.translate=d.moved=p),z!==d.scaled&&(b.style.scale=d.scaled=z);let Oe=n.pulled??(n.pulled={x:0,y:0,sx:1,sy:1});return Oe.x=A?d.x.x:0,Oe.y=A?d.y.x:0,Oe.sx=te?1:o,Oe.sy=te?1:T,R},lt=n=>{let a=Te.x-n.screenX,u=Te.y-n.screenY,c=Math.hypot(a,u),b=n.cursorLight||n.face?.follow?Te.mix:0;return{aim:b>0&&c>.5?Math.round(Math.atan2(u,a)*(360/Math.PI))*Math.PI/360:-Math.PI/2,mix:b}},Ut=(n,a)=>{let u=Nt.on&&a.pointerLight!==!1?U(n.glow.x):0;if(u<=0)return null;let c=.2126*a.surface[0]+.7152*a.surface[1]+.0722*a.surface[2],b=n.onBlob&&n.blob?Math.max(n.blob.hx,n.blob.hy):Math.max(a.hx,a.hy),d=U(Nt.size*2*b,Nt.sizeMin,Math.max(Nt.sizeMin,Nt.sizeMax));return[n.x,n.y,d,u*U(pe(Nt.strengthDark,Nt.strength,dn(.25,.6,c)))]},Lt=4,Ht=Array.from({length:Lt},(n,a)=>["uNear","uNearShape","uNearTint","uNearLine","uNearLook","uNearShade","uNearMirror","uNearGlow","uNearLight"].map(u=>`${u}[${a}]`)),Vt=Array.from({length:Lt},(n,a)=>`uNearPair[${a}]`),xt=Ht[0].length*4+2,ut=n=>n.refraction?n.strength*Math.max(0,n.tune?.mirror??1)*U((1-(n.face?.kitLight??n.refraction.frost))/.4):0,gn=n=>{let a=n.reflection?U(n.reflection.height*xe.reach,xe.reachMin,Math.max(xe.reachMin,xe.reachMax)):0;return{deep:Math.max(.01,xe.depth)*Math.max(1,Math.min(n.hx,n.hy,a||1/0)),reach:ut(n)>0&&n.reflection?a:0,soft:Math.max(0,xe.soft)*a}},kt=new Map,ra=new Set,Jt=!1,Ta=(n,a)=>{let u=We(n);if(!u||!a||a.width<2||a.height<2)return null;let c=a.scale&&a.scale>0?a.scale:1,b=Math.max(0,Math.min(a.radius,a.hx-.5,a.hy-.5)),d=a.refraction?(a.band??0)*a.unit:0;return{v:n,m:a,host:u,dialog:u.closest('dialog, [role="dialog"], [role="alertdialog"]'),g:c,sx:a.screenX,sy:a.screenY,x:a.screenX+a.bodyX*c,y:a.screenY,hx:Math.max(a.hx,.5*a.unit)*c,hy:Math.max(a.hy,.5*a.unit)*c,r:b*c,fr:Math.min(Math.max(b,d),Math.max(0,Math.min(a.hx,a.hy)-.5))*c,rest:na*a.unit*c,du:a.unit*c}},qn=n=>Number.parseInt(getComputedStyle(n).zIndex)||0,sa=(n,a,u,c,b)=>{let d=1/n.du,o=a.m,T=o.refraction,R=o.border?Math.max(0,o.borderWidth??1):0,A=o.border??o.color;b.push((a.x-n.sx)*d,(a.y-n.sy)*d,a.hx*d,a.hy*d),b.push(a.r*d,a.fr*d,Math.max(u*d,.001),Math.max(o.bevel,2)*a.du*d),b.push(o.color[0],o.color[1],o.color[2],T?U(T.frost):0),b.push(A[0],A[1],A[2],R>0?U(o.borderAlpha??1):0),b.push((T?.refract??0)*a.du*d,T?1:0,R*a.g*d,lt(o).aim),b.push(o.shadow*o.strength,o.shadowSoftness*a.du*d,o.shadowOffset*a.du*d,a.du*d);let $=gn(o),q=ut(n.m);b.push($.deep*a.g*d,$.reach*a.g*d,$.soft*a.g*d,q>0?ut(o)/q:0);let p=o.glow??ee(a.v);p?b.push((a.sx+p.x*a.g-n.sx)*d,(a.sy+p.y*a.g-n.sy)*d,p.r*a.g*d,Math.max(0,p.amount)):b.push(0,0,1,0);let I=qe.get(a.v),te=I?Ut(I,o):null;te?b.push((a.sx+te[0]*a.g-n.sx)*d,(a.sy+te[1]*a.g-n.sy)*d,te[2]*a.g*d,te[3]):b.push(0,0,1,0);let[z,Oe]=[qn(n.host),qn(a.host)];b.push((z!==Oe?Oe>z:n.host.compareDocumentPosition(a.host)&Node.DOCUMENT_POSITION_FOLLOWING)?1:0,c)},ia=n=>{let a=[],u=new Set;for(let o of tt){if(o.button!==!0||!o.visible)continue;u.add(o);let T=n.get(o);T===void 0&&n.set(o,T=o.lens(!1));let R=Ta(o,T);R&&a.push(R)}ra=u;let c=new Set,b=new Set,d=new Set;for(let o of a){let T=[];for(let p of a){if(p===o||o.dialog!==p.dialog||o.host.contains(p.host)||p.host.contains(o.host))continue;let I=Za(Math.min(o.rest,p.rest));if(I<=0)continue;let te=Math.max(Math.abs(p.x-o.x)-o.hx-p.hx,Math.abs(p.y-o.y)-o.hy-p.hy),z=I*(1-dn(.5,1,te/I));z>.05&&T.push({b:p,gap:te,k:z,join:(1-dn(I/4,I/2,te))*U(wn.light)})}T.sort((p,I)=>p.gap-I.gap);let R=[],A=[];for(let{b:p,k:I,join:te}of T.slice(0,Lt))sa(o,p,I,te,R),A.push(p.host);let $=kt.get(o.v);(($?.length??0)!==R.length||R.some((p,I)=>p!==$[I]))&&c.add(o.v),R.length?(kt.set(o.v,R),d.add(o.v)):kt.delete(o.v);let q=o.v.near??[];(q.length!==A.length||A.some(p=>!q.includes(p)))&&(o.v.near=A.length?A:void 0,b.add(o.v))}for(let o of[...kt.keys()])d.has(o)||(kt.delete(o),c.add(o));return{changed:c,regrouped:b}},Vn={grain:32,most:.85},Ca=(n,a,u,c,b,d)=>{let o=a.refraction;if(!o?.part||d||a.face||(o.blur??0)>0||(o.radial??0)>0||o.bezel&&o.bezel.depth>0||o.magnify<=-1||a.blob||a.droplet&&a.droplet.r>0||a.droplets?.length||n.button===!0&&wn.on&&kt.get(n)?.length)return null;let T=a.unit,R=o.magnify>=0?1:1/(1+o.magnify),A=Math.max(a.hx,T/2)+2,$=Math.max(a.hy,T/2)+2,q=Math.abs(o.refract)*(1+.35*Math.abs(o.dispersion))*T,p=Math.max(o.blurCenter,o.blurEdge)+Math.log2(Math.max(T*u/2.27,.001)),I=2**(Math.ceil(Math.max(p,0))+2)+4,te=(Xe,ot,rt)=>{let wt=Math.max(0,Math.floor(U(Xe*u,0,rt)-I)),ue=Math.min(rt,Math.ceil(U(ot*u,0,rt)+I)),se=Math.min(rt,Math.ceil((ue-wt)/Vn.grain)*Vn.grain);return[Math.max(0,Math.min(wt,rt-se)),se]},[z,Oe]=te(a.cx+Math.min(0,R*(a.bodyX-A))-q,a.cx+Math.max(0,R*(a.bodyX+A))+q,c),[Qe,ne]=te(a.cy-R*$-q,a.cy+R*$+q,b);return Oe*ne<Vn.most*c*b?{x:z,y:Qe,w:Oe,h:ne}:null},Ce=(n,a)=>!n||!!a&&n.x<=a.x&&n.y<=a.y&&n.x+n.w>=a.x+a.w&&n.y+n.h>=a.y+a.h,Rn={pad:3,most:.85},Yt=(n,a,u,c,b,d)=>{if(b||d||n.blob||n.droplet&&n.droplet.r>0||n.droplets?.length)return null;let o=n.unit,T=Math.max(n.hx/o,.5),R=Math.max(n.hy/o,.5),A=T,$=R,q=R;if(n.face){let Xe=(2.6*n.face.shadow.sigma+n.face.shadow.y+3)/o;A=T+Xe,$=R+Xe,q=R+Xe}if((!n.face||(n.face.share??1)<1)&&n.shadow*n.strength>0){let Xe=n.shadowSoftness,ot=n.shadowOffset;if(!(Xe>0)||!Number.isFinite(ot))return null;A=Math.max(A,T+1.5*Xe),$=Math.max($,R+Math.max(0,Xe-ot,1.5*Xe-1.6*ot)),q=Math.max(q,R+Math.max(0,Xe+ot,1.5*Xe+1.6*ot))}let p=o*a,I=(n.cx+n.bodyX)/o,te=n.cy/o,z=Math.max(0,Math.floor((I-A)*p)-Rn.pad),Oe=Math.min(u,Math.ceil((I+A)*p)+Rn.pad),Qe=Math.max(0,Math.floor((te-$)*p)-Rn.pad),ne=Math.min(c,Math.ceil((te+q)*p)+Rn.pad);return Oe>z&&ne>Qe&&(Oe-z)*(ne-Qe)<Rn.most*u*c?{x:z,y:Qe,w:Oe-z,h:ne-Qe}:null},la=(n,a,u,c,b=!1,d=!1)=>{let o=c!==void 0?c:n.lens(a),T=It.get(n);if(T||It.set(n,T={sent:[],box:""}),!o||o.width<2||o.height<2){n.ctx.clearRect(0,0,n.canvas.width,n.canvas.height),T.sent.length=0;return}let R=`${o.left}|${o.top}|${o.width}|${o.height}`;if(R!==T.box){T.box=R;let x=n.canvas.style;x.left=`${o.left}px`,x.top=`${o.top}px`,x.width=`${o.width}px`,x.height=`${o.height}px`}let A=Math.min(window.devicePixelRatio||1,2),$=Math.max(2,Math.round(o.width*A)),q=Math.max(2,Math.round(o.height*A));(n.canvas.width!==$||n.canvas.height!==q)&&(n.canvas.width=$,n.canvas.height=q,T.sent.length=0);let p=o.unit,I=o.refraction,te=!0,z,Oe,Qe=!!I&&I.paint.length>1,ne=_(o,A),Xe=I?.part?Ca(n,o,A,$,q,ne):null;if(I){z=N.get(n),z||N.set(n,z={back:{tex:null,w:0,h:0},front:{tex:null,w:0,h:0},w:0,h:0,skip:0,at:0,held:null,near:-1/0});let x=performance.now(),Pe=z.w===$&&z.h===q&&z.skip===ne,K=Ce(z.held,Xe);Te.active&&Math.abs(Te.x-o.screenX)<=o.width/2+un.reach&&Math.abs(Te.y-o.screenY)<=o.height/2+un.reach&&(z.near=x);let Ye=d&&x-z.near>un.after;if(te=!u&&Pe&&K&&(b||Ye||x-z.at<vn),!te){let et=ne?Math.max(2,Math.ceil($/2**ne)):$,it=ne?Math.max(2,Math.ceil(q/2**ne)):q,be=S(et,it,Qe?$:0,Qe?q:0);be.back.ctx.setTransform(1,0,0,1,0,0),be.back.ctx.clearRect(0,0,et,it),ne?be.back.ctx.setTransform(et/o.width,0,0,it/o.height,0,0):be.back.ctx.setTransform(A,0,0,A,0,0),Qe&&be.front&&(be.front.ctx.setTransform(1,0,0,1,0,0),be.front.ctx.clearRect(0,0,$,q),be.front.ctx.setTransform(A,0,0,A,0,0)),te=I.paint(be.back.ctx,(be.front??C).ctx)===!1&&Pe&&K,te||(Oe=be,z.w=$,z.h=q,z.skip=ne,z.at=x)}}gt.length=Ct.length=bt.length=0;let ot=I?U((1-(o.face?.kitLight??I.frost))/.4):0,rt=o.strength*Math.max(0,o.tune?.mirror??1)*ot,wt=!!o.face&&o.face.kitLight===void 0,ue=wt||rt>.001?o.reflection:void 0;if(a&&o.reflection&&!ue){let x=ie.get(n);x&&(x.due=!0)}let se,Sn=!1,Gt,vt=-1;if(ue){let x=ie.get(n);x||(xe.fade>0&&Z(),ie.set(n,x={pic:{tex:null,w:0,h:0},was:{tex:null,w:0,h:0},next:{tex:null,w:0,h:0},since:0,over:0,even:!1,dx:0,dy:0,glance:null,w:0,h:0,at:0,left:0,top:0,reach:0,due:!0,timer:0,busy:!1})),Gt=x;let Pe=x,K=U(ue.height*xe.reach,wt?84:xe.reachMin,Math.max(xe.reachMin,xe.reachMax,wt?84:0)),Ye=Math.max(2,Math.ceil((o.width+2*K)*we)),et=Math.max(2,Math.ceil((o.height+2*K)*we)),it=performance.now();if((a||ue.live&&u||x.w!==Ye||x.h!==et||x.reach!==K)&&(x.due=!0),!(x.due&&x.w&&n.around==="moving"&&!ue.live)){if(x.due&&x.w&&mt&&!ue.live&&it-x.at<$e)x.busy=!0;else if(x.due&&x.w&&it-x.at<re)x.timer||(x.timer=window.setTimeout(()=>{Pe.timer=0,ie.get(n)===Pe&&(n.repaint=!0,G())},re-(it-x.at)));else if(x.due){x.due=!1,(oe.canvas.width!==Ye||oe.canvas.height!==et)&&(oe.canvas.width=Ye,oe.canvas.height=et);let be=oe.ctx;be.setTransform(1,0,0,1,0,0),be.clearRect(0,0,Ye,et),be.setTransform(we,0,0,we,K*we,K*we),ue.paint(be,K),se=x,x.since&&it-x.since>=x.over&&me(x);let Ft=Math.max(0,ue.live?Math.min(xe.fade,re):xe.fade),$t=x.pic.tex!==null&&x.w===Ye&&x.h===et&&x.reach===K,Bn=Ft>0?le(oe.canvas):null;$t&&Bn&&x.glance&&Tt(Bn,x.glance)&&Z()?(Sn=!0,x.since=it,x.over=Ft,x.even=!!ue.live,x.dx=(o.left-x.left)*we/Ye,x.dy=-(o.top-x.top)*we/et):$t||(x.since=0),x.glance=Bn,x.w=Ye,x.h=et,x.at=it,x.left=o.left,x.top=o.top,x.reach=K,Q.push(x),te=!1}}if(x.since){te=!1;let be=(it-x.since)/x.over;vt=be>=1?1:x.even?be:.5-.5*Math.cos(Math.PI*be),be<1&&Ne.add(n)}E("uAroundBox",(x.left-o.left-x.reach)/p,(x.top-o.top-x.reach)/p,x.w/we/p,x.h/we/p),E("uAroundScale",we*p),E("uReach",K/p)}else E("uAroundBox",0,0,1,1),E("uAroundScale",1),E("uReach",0);E("uTextured",I?1:0),E("uRefract",I?.refract??0),E("uMag",I?.magnify??0),E("uDisp",I?.dispersion??0),E("uBlurCenter",I?.blurCenter??0),E("uBlurEdge",I?.blurEdge??0),E("uBlurShift",Math.log2(Math.max(p*A/2.27,.001))),E("uFrost",I?.frost??0),E("uBackSkip",ne),E("uFrostBlur",Math.max(0,I?.blur??0)/p),E("uFrostMix",U(I?.blurMix??1));let In=Math.max(0,I?.radial??0);E("uRadial",In*window.innerWidth/p,In*window.innerHeight/p);let yt=I?.bezel&&I.bezel.depth>0?I.bezel:void 0;E("uBezel",yt?yt.depth/p:0,yt?yt.bend/p:0,yt?U(yt.zoom??1,.25,8):1,yt?Math.max(0,yt.split??0):0),E("uBezelShine",yt?U(yt.shine??0):0);let Re=o.face;if(Re||I?.tab||o.frame){let x=o.frame;E("uFrame",x?.shine??0,x?.sheen??0,x?.hairline??0,x?.hairlineCap??0),E("uFrameOn",U(x?.body??0),x?1:0),E("uTab",I?.tab?.lift??0,I?.tab?.size??0,I?.tab?.zoom??1,I?.tab?.dark?1:0),E("uFace",Re?.lift??0,Re?.gain??0,Re?.curve??0,Re?.saturation??0),E("uFaceBend",Re?.bezel??0,Re?.pull??0,U(Re?.dim??0),Re?.gamma??1),E("uFaceLight",Re?.shine??0,Re?.sheen??0,Re?.hairline??0,Re?.hairlineCap??0),E("uFaceMore",U(Re?.share??1),Math.max(0,Re?.frost??I?.blur??0)/p,Math.max(1,Re?.spread??3)/p);let Pe=Re?.tint;E("uFaceTint",Pe?.color[0]??0,Pe?.color[1]??0,Pe?.color[2]??0,U(Pe?.alpha??0)),E("uFaceMade",Re?.split??0,Re?.squircle?1:U(x?.body??0)),E("uFaceAim",Re?.kitLight!==void 0?-1:(Re?.follow??0)*lt(o).mix),E("uFaceCast",Re?.shadow.y??0,Re?.shadow.sigma??1,Re?.shadow.alpha??0,I?.tab?.px??1)}E("uCssPx",1/p),E("uSize",$,q),E("uRoom",Math.max(0,o.room?.x??0)*A,Math.max(0,o.room?.top??0)*A),E("uUnit",p*A),E("uDevicePx",1/(p*A)),E("uCenter",o.cx/p,o.cy/p),E("uHalf",Math.max(o.hx/p,.5),Math.max(o.hy/p,.5));let je=Math.max(0,Math.min(o.radius,o.hx-.5,o.hy-.5)/p);E("uRadius",je);let sn=I?yt?yt.depth/p:o.band??0:0;E("uBand",sn);let Xt=x=>Math.min(Math.max(x,sn),Math.max(0,(Math.min(o.hx,o.hy)-.5)/p));E("uFieldRadius",Xt(je));let[Fn,jn,ca,La]=o.corners?o.corners.map(x=>Math.max(0,Math.min(x,o.hx-.5,o.hy-.5)/p)):[je,je,je,je];E("uCorners",Fn,jn,ca,La),E("uFieldCorners",Xt(Fn),Xt(jn),Xt(ca),Xt(La)),E("uBodyX",o.bodyX/p),E("uDrop",(o.droplet?.x??0)/p,(o.droplet?.r??0)/p,(o.droplet?.k??0)/p);let ce=o.droplets,Fa=ce?Math.min(Do.length,ce.length):0;E("uDropCount",Fa);for(let x=0;x<Fa;x++)E(Do[x],ce[x].x/p,ce[x].y/p,ce[x].r/p,ce[x].k/p);let Ze=o.blob;E("uBlob",(Ze?.x??0)/p,(Ze?.y??0)/p,(Ze?.hx??0)/p,(Ze?.hy??0)/p),E("uBlobShape",(Ze?.r??0)/p,(Ze?.k??0)/p),E("uBlobNeck",(Ze?.neck?.x??0)/p,(Ze?.neck?.w??0)/p),E("uBlobFade",Ze?.fade?.amount??0,Ze?.fade?.reach??.5);let Qt=Ze?.material;E("uBlobMat",U(Qt?.frost??0),Math.max(0,Qt?.blur??0)/p,Math.max(.05,Qt?.bendCurve??1.6),.35*Math.max(.05,Qt?.bendDepth??1)),E("uBlobLine",Math.max(0,Qt?.borderWidth??0)/p,U(Qt?.borderAlpha??0),Qt?1:0,U(Qt?.borderShade??1));let da=Qt?.color??o.color;E("uBlobLook",da[0],da[1],da[2],Math.max(0,Qt?.saturation??o.tune?.saturation??1)),E("uBevel",Math.max(o.bevel,2));let _t=o.tune??{};E("uRim",.55*o.strength*(_t.rim??1)),E("uCaustic",.08*o.strength*(_t.caustic??1)),E("uInner",.1*o.strength*(_t.inner??1)),E("uTopRefl",.3*o.strength*(_t.reflection??1)),E("uTopBase",.02*o.strength*(_t.reflection??1)),E("uRimWidth",Math.max(.05,_t.rimWidth??1)),E("uFresnel",.02*(_t.fresnel??1));let ha=o.reflection?U(o.reflection.height*xe.reach,xe.reachMin,Math.max(xe.reachMin,xe.reachMax)):0,Ba=Math.max(.01,xe.depth)*Math.max(1,Math.min(o.hx,o.hy,ha||1/0))/p;E("uMirror",U(xe.line)*rt,xe.band*rt,Ba,U(xe.dim)),E("uSoft",Math.max(0,xe.soft)*ha/p);let fa=Math.max(xe.near+xe.mid+xe.far,.001);E("uSeen",xe.near/fa,xe.mid/fa,xe.far/fa,Math.max(0,xe.gain)),E("uBounce",Math.max(0,xe.bounce),U(xe.tint)*ot),E("uFall",Math.max(.05,xe.fall)),E("uUnder",Math.max(0,xe.under),Math.max(xe.under+.001,xe.underFull)),E("uBendCurve",Math.max(.05,_t.bendCurve??1.6)),E("uEdgeBand",.35*Math.max(.05,_t.bendDepth??1)),E("uSaturation",Math.max(0,_t.saturation??1)),E("uFrostEdge",Math.max(.05,_t.frostEdge??1)),E("uShadow",o.shadow*o.strength),E("uShadowSoft",o.shadowSoftness),E("uShadowOffset",o.shadowOffset),E("uShadowFlush",o.shadowFlush?1:0),E("uSurface",...o.surface),E("uColor",...o.color),E("uEdgeClear",o.edgeClear),E("uBorder",...o.border??o.color);let ma=o.outline&&o.outline.alpha>0?Math.max(0,o.outline.width):0;E("uBorderWidth",o.border?(Math.max(0,o.borderWidth??1)+ma)/p:0),E("uOutline",...o.outline?.color??o.color,ma?U(o.outline.alpha):0),E("uOutlineWidth",ma/p),E("uBorderAlpha",U(o.borderAlpha??1));let{aim:Le,mix:Dt}=lt(o);E("uLightDir",Math.cos(Le),Math.sin(Le)),E("uLightMix",Dt);let Ge=o.glow??ee(n);E("uGlow",(Ge?.x??0)/p,(Ge?.y??0)/p,(Ge?.r??0)/p,Math.max(0,Ge?.amount??0)),E("uGlowHalo",Ge?.halo?Ge.halo.around==="blob"&&Ze?2:1:0,U(Ge?.halo?.amount??0)),E("uGlowBlob",U(Ge?.blob??1));let ye=qe.get(n),st=o.lightOf&&o.lightOf!==n?qe.get(o.lightOf):void 0;if(st)ye={...st,x:st.x+st.sx-st.bodyX-o.screenX,y:st.y+st.sy-o.screenY};else if(Nt.on&&o.pointerLight!==!1){if(!ye){let Pe=We(n);ye={glow:{x:0,v:0},x:0,y:0,press:!1,key:!1,free:!!Pe&&getComputedStyle(Pe).pointerEvents==="none",sx:0,sy:0,hx:0,hy:0,bodyX:0,blob:null,onBlob:!1},qe.set(n,ye)}ye.sx=o.screenX+o.bodyX,ye.sy=o.screenY,ye.hx=o.hx,ye.hy=o.hy,ye.bodyX=o.bodyX,ye.blob=Ze?{x:Ze.x,y:Ze.y,hx:Ze.hx,hy:Ze.hy}:null;let x=ye.press||ge.id!==-1&&yn(n,ye)&&$n(n);x!==ye.press&&(on=!0,x&&(ye.x=ge.x-o.screenX,ye.y=ge.y-o.screenY,ye.onBlob=Be(ye)&&(Math.abs(ge.x-ye.sx)>ye.hx||Math.abs(ge.y-ye.sy)>ye.hy))),ye.press=x}let Ke=ye?Ut(ye,o):null;Ke?E("uLight",Ke[0]/p,Ke[1]/p,Ke[2]/p,Ke[3]):E("uLight",0,0,1,0);let Je=n.button===!0&&wn.on?kt.get(n):void 0,Mt=Je?Math.min(Lt,Je.length/xt):0;E("uNearCount",Mt),Mt&&E("uNearFade",Math.max(.01,wn.lightFade));for(let x=0;x<Mt;x++){let Pe=Ht[x];for(let K=0;K<Pe.length;K++){let Ye=x*xt+K*4;E(Pe[K],Je[Ye],Je[Ye+1],Je[Ye+2],Je[Ye+3])}E(Vt[x],Je[x*xt+xt-2],Je[x*xt+xt-1])}if(te&&T.sent.length===gt.length&&gt.every((x,Pe)=>x===T.sent[Pe]))return;T.sent=gt.slice(),(t.width<$||t.height<q)&&(t.width=Math.max(t.width,$),t.height=Math.max(t.height,q)),e.viewport(0,0,$,q),e.activeTexture(e.TEXTURE0),z&&Oe?z.held=v(z.back,Oe.back.canvas,!0,Xe):e.bindTexture(e.TEXTURE_2D,z?.back.tex??Bt.back),e.activeTexture(e.TEXTURE1),z&&Oe?.front&&Qe?v(z.front,Oe.front.canvas,!1):e.bindTexture(e.TEXTURE_2D,Qe&&z?.front.tex||Bt.front),se&&Sn?([se.pic,se.was]=[se.was,se.pic],e.activeTexture(e.TEXTURE5),v(se.next,oe.canvas,!0)):se&&(e.activeTexture(se.since?e.TEXTURE5:e.TEXTURE2),v(se.since?se.next:se.pic,oe.canvas,!0)),Gt?.since&&(vt>=1?me(Gt):He(Gt,vt,$,q)),e.activeTexture(e.TEXTURE2),e.bindTexture(e.TEXTURE_2D,Gt?.pic.tex||Bt.back);let bn=Re||I?.tab||o.frame?fn():At;H!==bn&&(H=bn,e.useProgram(bn.program)),mn();let Se=I&&!Ze?.material?Math.max(0,I.blur??0)*Math.min(1,Math.max(.05,_t.frostEdge??1))*A:0,Ae=Se>=nt.sigma&&4*o.hx*o.hy*A*A>=nt.area?Math.min(nt.most,Math.floor(Se/nt.texel)):0,dt=Ae>=2?Math.ceil($/Ae)+1:0,ht=Ae>=2?Math.ceil(q/Ae)+1:0;if(Ae>=2&&nn(dt,ht)){let x=1/(Ae*P.w),Pe=1/(Ae*P.h);e.activeTexture(e.TEXTURE3),e.bindTexture(e.TEXTURE_2D,Bt.front),e.bindFramebuffer(e.FRAMEBUFFER,P.fbo),e.invalidateFramebuffer(e.FRAMEBUFFER,[e.COLOR_ATTACHMENT0]),e.viewport(0,0,dt,ht),e.uniform4f(H.frostPassAt,1,Ae,x,Pe),e.drawArrays(e.TRIANGLES,0,3),e.bindFramebuffer(e.FRAMEBUFFER,null),e.viewport(0,0,$,q),e.bindTexture(e.TEXTURE_2D,P.tex),e.uniform4f(H.frostPassAt,2,Ae,x,Pe),H.frostPassHeld=2}else H.frostPassHeld&&(e.uniform4f(H.frostPassAt,0,1,0,0),H.frostPassHeld=0);let _e=Yt(o,A,$,q,Mt,!!Ge?.halo);_e&&(e.enable(e.SCISSOR_TEST),e.scissor(_e.x,q-_e.y-_e.h,_e.w,_e.h)),e.drawArrays(e.TRIANGLES,0,3),n.ctx.clearRect(0,0,$,q),_e?(e.disable(e.SCISSOR_TEST),n.ctx.drawImage(t,_e.x,t.height-q+_e.y,_e.w,_e.h,_e.x,_e.y,_e.w,_e.h)):n.ctx.drawImage(t,0,t.height-q,$,q,0,0,$,q),n.drawn?.()},Ln=new Set,Pn=n=>{let a=!1;for(let u of[...Ln])u(n)?a=!0:Ln.delete(u);return a},Gn=!1,Dn=0,Wt=n=>{let a=Dn?Math.min((n-Dn)/1e3,.03333333333333333):.016666666666666666;Dn=n,Gn=Pn(a),Gn?requestAnimationFrame(Wt):Dn=0},ua=()=>{Gn||!Ln.size||(Gn=!0,requestAnimationFrame(Wt))},On=0,Nn=0,Ra=n=>{if(On=0,pn)return;let a=Nn?Math.min((n-Nn)/1e3,1/30):1/60;Nn=n;let u=St.matches,c=Te.active&&!u?1:0,b=Te.mix;Te.mix+=(c-Te.mix)*Math.min(1,a*6),Math.abs(Te.mix-c)<.002&&(Te.mix=c);let d=Te.moved||Te.mix!==b;Te.moved=!1;let o=Te.mix!==c;mt=tn||o,Pn(a)&&(o=mt=!0);let T=wn.on;if(!T&&kt.size){for(let p of kt.keys())p.near=void 0,p.dirty=!0;kt.clear()}let R=[],A=!1,$=!1,q=Jt;Jt=!1;for(let p of tt){let I=p.step(a,u),te=at(p,a,u),z=I||te,Oe=k(p,a,u),Qe=Ee(p,a,u),ne=Oe||Qe;(z||ne)&&(o=mt=!0);let Xe=T&&p.button===!0;Xe&&p.visible!==ra.has(p)&&(q=!0);let ot=Ne.delete(p);if(!p.visible)continue;let rt=p.repaint===!0;if(p.around==="changed"){let wt=ie.get(p);wt&&A?$=!0:(p.around=void 0,wt&&(A=ot=wt.due=!0))}if(z||ne||p.dirty||rt||d||ot){let wt=!(z||ne||p.dirty||rt||d),ue=p.dirty;p.dirty=!1,p.repaint=!1;let se=!(z||ne||ue||rt);Xe?R.push({v:p,refresh:ue,repaint:z||ue||rt,kept:wt,lightOnly:se}):la(p,ue,z||ue||rt,void 0,wt,se)}}if(T&&(R.length||q)){let p=new Map;for(let z of R)p.set(z.v,z.v.lens(z.refresh));let{changed:I,regrouped:te}=ia(p);for(let z of R)la(z.v,z.refresh,z.repaint||te.has(z.v),p.get(z.v),z.kept,z.lightOnly&&!I.has(z.v)&&!te.has(z.v));for(let z of I)z.visible&&!R.some(Oe=>Oe.v===z)&&la(z,!1,te.has(z),p.get(z))}if(on&&(o=!0),on=!1,o)for(let p of Q)p.busy=!0;if(Q.length=0,tn=o,o)G();else{On||(Nn=0);let p=!1;for(let[I,te]of ie)te.busy&&(te.busy=!1,te.due=!0,te.at=0,I.repaint=!0,p=!0);p&&G()}(Ne.size||$)&&G()},G=()=>{!On&&!pn&&(On=requestAnimationFrame(Ra))},Ie=()=>{for(let n of tt)n.dirty=!0;G()},Ve=120,ve={at:0,timer:0,boxes:new Set,beside:new Set},jt=()=>{let n=Ve-(performance.now()-ve.at);if(n>1){ve.timer=window.setTimeout(jt,n);return}ve.timer=0,ve.boxes.clear();let a=!1;for(let u of ve.beside)tt.has(u)&&(u.around="changed",a=!0);ve.beside.clear(),a&&G()};window.addEventListener("scroll",n=>{let a=n.target instanceof Element?n.target:null;if(!(!a||!ie.size)){if(!ve.boxes.has(a)){ve.boxes.add(a);let u;for(let[c,b]of ie){if(!c.visible||!b.w||ve.beside.has(c)||a.contains(c.canvas))continue;u??=a.getBoundingClientRect();let d=c.canvas.getBoundingClientRect();u.right>d.left-b.reach&&u.left<d.right+b.reach&&u.bottom>d.top-b.reach&&u.top<d.bottom+b.reach&&(ve.beside.add(c),c.around="moving")}}ve.at=n.timeStamp,ve.timer||(ve.timer=window.setTimeout(jt,Ve))}},{passive:!0,capture:!0}),window.addEventListener("pointermove",n=>{n.pointerType==="mouse"&&(Te.x=n.clientX,Te.y=n.clientY,Te.active=!0,Te.moved=!0,G())},{passive:!0}),document.documentElement.addEventListener("pointerleave",()=>{Te.active=!1,Te.moved=!0,G()}),window.addEventListener("pointerdown",n=>{if(!Ue.on||n.button!==0||St.matches||!(n.target instanceof Node)||Qa.has(n))return;let a=null,u=null;for(let d of tt){let o=We(d);if(!(d.pull!==!0||!o||!o.contains(n.target)||o.matches(':disabled, [data-disabled], [aria-disabled="true"]'))){if(he.get(d)?.by)return;(!u||u.contains(o))&&(a=d,u=o)}}if(!a||!u)return;let c=ze(a);if(!c.moved){let d=getComputedStyle(u).translate;c.own=!d||d==="none"?null:d.split(" ")}let b=Rt(u,c);c.by={id:n.pointerId,x:n.clientX,y:n.clientY,nowX:n.clientX,nowY:n.clientY,cx:b.x,cy:b.y,lastX:b.x,lastY:b.y,size:Math.max(u.offsetWidth,u.offsetHeight)},c.driftX=c.driftY=0,a.held=!0,G()},{passive:!0,capture:!0}),window.addEventListener("pointermove",n=>{for(let a of he.values())a.by?.id===n.pointerId&&(a.by.nowX=n.clientX,a.by.nowY=n.clientY,G())},{passive:!0,capture:!0});let ct=n=>{for(let[a,u]of he)u.by?.id===n.pointerId&&(ke(a,u),G())};window.addEventListener("pointerup",ct,{passive:!0,capture:!0}),window.addEventListener("pointercancel",ct,{passive:!0,capture:!0});let Pt=()=>{Te.moved=!0,G()};window.addEventListener("pointermove",n=>{!Nt.on||n.pointerId!==ge.id||(ge.x=n.clientX,ge.y=n.clientY,ge.over=n.target,Pt())},{passive:!0,capture:!0}),window.addEventListener("pointerdown",n=>{!Nt.on||n.button!==0||Qa.has(n)||(ge.x=n.clientX,ge.y=n.clientY,ge.over=n.target,ge.id=n.pointerId,Pt())},{passive:!0,capture:!0});let rn=n=>{if(n.pointerId===ge.id){ge.id=-1;for(let a of qe.values())a.press=!1;Pt()}};window.addEventListener("pointerup",rn,{passive:!0,capture:!0}),window.addEventListener("pointercancel",rn,{passive:!0,capture:!0}),window.addEventListener("pointerdown",n=>{if(n.button!==0||Qa.has(n)||!(n.target instanceof Node))return;let a=n.target instanceof Element?n.target.closest(O):null,u=a&&!a.matches('[data-disabled], [aria-disabled="true"]')?a:null,c=null,b=null;for(let o of tt){let T=We(o);!T||T.matches(':disabled, [data-disabled], [aria-disabled="true"]')||(o.button===!0||!!o.flash?!(o.pressArea??T).contains(n.target):!u||o.choices===!1||!o.visible||!T.contains(u))||(!b||b.contains(T))&&(c=o,b=T)}let d=c&&j(c,n.clientX,n.clientY,c.button===!0||c.flash?void 0:u??void 0);d&&(d.by=n.pointerId)},{passive:!0,capture:!0});let Mn=n=>{for(let a of B.values())a.by===n.pointerId&&(a.by=-1,G())};window.addEventListener("pointerup",Mn,{passive:!0,capture:!0}),window.addEventListener("pointercancel",Mn,{passive:!0,capture:!0});let zn=n=>{if(n.key!==" "&&n.key!=="Enter")return;let a=n.type==="keydown";if(a&&n.repeat)return;if(!a){for(let T of B.values())T.key=!1;return G()}let u=document.activeElement;if(!u)return;let c=u.closest(O),b=c&&!c.matches('[data-disabled], [aria-disabled="true"]')?c:null,d=null,o=null;for(let T of tt){let R=We(T);if(!(!R||R.matches(':disabled, [data-disabled], [aria-disabled="true"]')))if(T.button===!0){if(!u.contains(T.canvas))continue;let A=j(T);A&&(A.key=!0)}else b&&T.choices!==!1&&T.visible&&R.contains(b)&&(!o||o.contains(R))&&(d=T,o=R)}if(d&&b){let T=b.getBoundingClientRect(),R=j(d,T.left+T.width/2,T.top+T.height/2,b);R&&(R.key=!0)}G()};window.addEventListener("keydown",zn,!0),window.addEventListener("keyup",zn,!0),window.addEventListener("focusout",()=>{for(let n of B.values())n.key=!1;G()},!0);let Yn=n=>{if(n.key!==" "&&n.key!=="Enter")return;let a=n.type==="keydown";if(a&&(!Nt.on||n.repeat))return;let u=document.activeElement;for(let[c,b]of qe){let d=a&&!b.free&&!!u&&u.contains(c.canvas);d&&!b.key&&!b.press&&(b.x=b.bodyX,b.y=0),b.key=d}G()};return window.addEventListener("keydown",Yn,!0),window.addEventListener("keyup",Yn,!0),window.addEventListener("focusout",()=>{for(let n of qe.values())n.key=!1;G()},!0),new MutationObserver(Ie).observe(document.documentElement,{attributes:!0,attributeFilter:["class","data-theme","style"]}),new MutationObserver(Ie).observe(document.body,{attributes:!0,attributeFilter:["data-theme"],subtree:!0}),window.matchMedia("(prefers-color-scheme: dark)").addEventListener("change",Ie),window.addEventListener("resize",Ie,{passive:!0}),t.addEventListener("webglcontextlost",()=>{pn=!0;for(let n of tt)n.lost(),n.ctx.clearRect(0,0,n.canvas.width,n.canvas.height);for(let[n,a]of he){let u=We(n);n.held=!1,u&&a.moved&&(u.style.translate=""),u&&a.scaled&&(u.style.scale="")}he.clear(),ua(),za=void 0}),{prepare:qt,add:n=>{tt.add(n),Jt=!0,G()},remove:n=>{tt.delete(n),qe.delete(n),B.delete(n),n.button===!0&&(Jt=!0,G()),kt.delete(n),ra.delete(n),n.near=void 0;let a=he.get(n);if(a){he.delete(n),n.held=!1;let b=We(n);b&&a.moved&&(b.style.translate=""),b&&a.scaled&&(b.style.scale="")}let u=ie.get(n);u&&(ie.delete(n),Ne.delete(n),clearTimeout(u.timer),e.deleteTexture(u.pic.tex),e.deleteTexture(u.was.tex),e.deleteTexture(u.next.tex));let c=N.get(n);c&&(N.delete(n),e.deleteTexture(c.back.tex),e.deleteTexture(c.front.tex))},wake:G,light:(n,a)=>{n.button===!0||a?.press?j(n,void 0,void 0,void 0,a?.on,a?.press===!0&&n.button!==!0,a?.brief):j(n,void 0,void 0,a?.on??We(n)??void 0,void 0,!1,a?.brief)},lit:n=>(B.get(n)?.glow.x??0)>.004||(qe.get(n)?.glow.x??0)>.004,drive:n=>(Ln.add(n),pn?ua():G(),()=>{Ln.delete(n)}),resolveColor:F}}var za;function aa(){return typeof window>"u"?null:(za===void 0&&(za=Tr()),za)}var va={frosted:.29,clear:.55,hold:.35,fade:.5},eo={dim:.35,busy:.25,frost:3},zo={text:1.5,light:.5},to={reading:.03,dim:.06,frost:1},oa=16,Io=384,ya=(t,e,r)=>{let l=Math.min(1,Math.max(0,(r-t)/(e-t)));return l*l*(3-2*l)},Uo=t=>ya(.1,.4,t.detail),en;function Ho(t,e,r,l){en===void 0&&(en=document.createElement("canvas").getContext("2d",{willReadFrequently:!0}));let i=Math.max(2,Math.min(Io,Math.round(e.w/r))),h=Math.max(2,Math.min(Io,Math.round(e.h/r)));if(!en)return null;(en.canvas.width<i||en.canvas.height<h)&&(en.canvas.width=Math.max(en.canvas.width,i),en.canvas.height=Math.max(en.canvas.height,h)),en.fillStyle=l,en.fillRect(0,0,i,h),en.drawImage(t,e.x,e.y,e.w,e.h,0,0,i,h);let g;try{g=en.getImageData(0,0,i,h).data}catch{return null}let y=(D,W)=>{let V=(Math.min(h-1,W)*i+Math.min(i-1,D))*4;return(.2126*g[V]+.7152*g[V+1]+.0722*g[V+2])/255},w=0,f=0,s=0,m=0;for(let D=0;D<oa;D++)for(let W=0;W<oa;W++){let V=Math.abs(Math.sin(W*12.9898+D*78.233)*43758.5453)%1,J=Math.abs(Math.sin(W*39.3468+D*11.135)*43758.5453)%1,S=Math.floor((W+V)/oa*i),M=Math.floor((D+J)/oa*h),_=y(S,M);m+=Math.abs((y(S+1,M)+y(S+2,M))/2-_)+Math.abs((y(S,M+1)+y(S,M+2))/2-_),w+=_,f+=_*_,s+=_>=.6?1:0}let v=oa*oa,L=Math.min(2,Math.max(1,1/r)),C=w/v;return{luma:C,contrast:Math.min(1,2*Math.sqrt(Math.max(0,f/v-C*C))),bright:s/v,detail:Math.min(1,2*m*L/v)}}var no=t=>{let e=Uo(t);return{dim:eo.dim*ya(.3,.75,Math.max(t.luma,2*t.bright))+eo.busy*e*ya(.03,.2,t.bright),frost:eo.frost*e}},ao=(t,e)=>e==="light"?t.luma<.6||t.contrast>.32?"dark":"light":t.luma>.7&&t.contrast<.22?"light":"dark";function Wo(t,e){let r=null,l=null,i=e?"dark":"light",h=e?1:0,g=0,y=w=>{if(!r)return!0;if(!t)return Object.keys(w).some(m=>Math.abs(w[m]-r[m])>to.reading);let[f,s]=[no(r),no(w)];return ao(w,i)!==ao(r,i)||Math.abs(s.dim-f.dim)>=to.dim||Math.abs(s.frost-f.frost)>=to.frost};return{read:w=>y(w)?(r=w,!0):!1,step:(w,f)=>{if(!r)return!1;let s=!l,m=!1;if(!l||f)l=r;else if(l!==r){let v=1-Math.exp(-Math.min(w,.1)/(t?va.clear:va.frosted)),L={...l};for(let C of Object.keys(L))L[C]+=(r[C]-L[C])*v;m=Object.keys(L).some(C=>Math.abs(L[C]-r[C])>.004),l=m?L:r}if(t){let v=ao(r,i);g=v===i?0:g+w,v!==i&&(s||f||g>=va.hold)&&(i=v,g=0);let L=i==="dark"?1:0;h=s||f?L:h<L?Math.min(L,h+w/va.fade):Math.max(L,h-w/va.fade),m||=h!==L||g>0}return m},tone:()=>t&&r?i:null,apply:(w,f=null)=>{if(!l)return;let s=Uo(l);if(t){let L=no(l);w.frost=Math.max(w.frost??0,Math.round(L.frost/1.5)*1.5);let C=f?f==="light"?1:0:h;w.dim=L.dim*C*C*(3-2*C);return}let m=Math.round(s*12)/64;w.lift=w.lift*(1-m)+((f?f==="light":e)?0:m),w.gain*=1-m,w.curve*=1-m,w.saturation*=1-m;let v=l.luma*(1-s)*(1-ya(.1,.4,l.contrast));w.shadow={...w.shadow,alpha:Math.min(1,w.shadow.alpha*(1+zo.text*s)*(1-zo.light*ya(.6,.95,v)))}}}}var Cr=go(null);function Ua(t,e="liquid"){let r=bo(Cr);return t??r??e}var Cn={frost:10,light:{gamma:1.4,lift:128/255,gain:.55,curve:.06,saturation:1.2,shine:.198,sheen:.099,hairline:.38,hairlineCap:.3},dark:{gamma:.8,lift:30/255,gain:.83,curve:.405,saturation:1.3,shine:.275,sheen:.0825,hairline:.46,hairlineCap:0},shadow:{control:{y:7,sigma:2.2,alpha:.012},panel:{y:8,sigma:12,alpha:.06},floating:{y:8,sigma:24,alpha:.12},floatingDark:{y:8,sigma:24,alpha:.18}}},Ma={bezel:.36,pull:1.3,split:.22,light:{shine:.165,sheen:.099,hairline:.34,hairlineCap:.3},dark:{shine:.22,sheen:.0825,hairline:.34,hairlineCap:0}};function ro(t,e){if(e<.45)return null;let r=.2126*t[0]+.7152*t[1]+.0722*t[2];return r<.52?"light":r>.78?"dark":null}function Xo(t,e=1){let{shine:r,sheen:l,hairline:i,hairlineCap:h}=t?Cn.dark:Cn.light;return{shine:r,sheen:l,hairline:i,hairlineCap:h,body:e}}var oo={follow:1,shine:1.5,dark:{gain:.62,curve:.34}};function Ha(t,e,r,l,i=!1,h=.5){let g=l?Cn.dark:Cn.light,y=Math.max(1,Math.min(e,r)),w=U((y-64)/96),{control:f,panel:s,floating:m,floatingDark:v}=Cn.shadow,L=t==="hybrid",C=t==="clear",D=t==="frosted"?U(h)-.5:0,W=1-(l?.3:.5)*D;return{...D?{...g,lift:l?g.lift:U(g.lift*(1+.5*D)),gain:g.gain*W,curve:g.curve*W,saturation:g.saturation*(1-.4*D)}:g,...D?{frost:Cn.frost*(1+.8*D)}:void 0,...C?{frost:0,lift:0,gain:1,curve:0,saturation:1,split:Ma.split}:void 0,...L&&l?oo.dark:void 0,shine:g.shine*(L?oo.shine:1),...C?l?Ma.dark:Ma.light:void 0,dark:l,follow:L&&!l?oo.follow:void 0,...L&&l?{kitLight:.6,hairline:0}:void 0,bezel:Math.min(20,y*(C?Ma.bezel:.25)),pull:Math.min(C?Ma.pull:1,120/y),shadow:i?l?v:m:{y:pe(f.y,s.y,w),sigma:pe(f.sigma,s.sigma,w),alpha:pe(f.alpha,s.alpha,w)}}}var _o=1.08,Rr=1.04,$o=.08,Lr=6,Fr=.25,qo=new WeakMap;var Vo=new WeakMap;var Sa={tint:.85,blur:3,in:14,out:7,after:500},Br=200,Yo=.16,jo=.15,Wa={x:24,y:20},Ea={amount:.5,in:30,out:5,even:4,back:12},Xa={after:120,apart:50},Ko=0,Jo=0;function Ar(t,e){let r=()=>{let l=Math.max(Ko,Jo+Xa.after)-performance.now();if(l>0)return t(window.setTimeout(r,l));Ko=performance.now()+Xa.apart,t(0),e()};t(window.setTimeout(r,Xa.after))}var so=24,io=128,Pr=`
${No}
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
`;function lo(){return En("style",{href:"liquid-glass",precedence:"default",children:Pr})}function Qo({material:t="clear",droplet:e="none",tint:r,blur:l,backdrop:i,live:h=!1,slack:g=0,except:y,trigger:w,disabled:f=!1,swell:s=!0,flash:m=0,pulse:v,pulseHold:L,pull:C=!0,restHeight:D,optics:W,surface:V,darkSurface:J,look:S,floating:M=!1}){let _=Ua(V==="clear"?void 0:V),N=V==="clear"?V:_,oe=t==="clear"&&N!=="liquid"?N:null,Q=oe&&(J??oe),ie=oe==="frosted"||oe==="clear"?S:void 0,we=ie?.amount??.5,Ne=ie?.color??"",fe=!!ie?.adaptive,de=!!ie,De=r??.6,Me=l??0,le=!oe&&r===void 0&&l===void 0&&W?.dark?.tint===void 0,Tt=Zt(null),ae=Zt(e);ae.current=e;let Z=Math.max(0,typeof g=="number"?g:g.x??0),me=Math.max(0,typeof g=="number"?g:g.y??0),He=typeof g=="object"&&!!g.fixedWidth,re=Zt({tint:De,blur:Me,covers:le,optics:W,restHeight:D,surfaced:oe,surfacedDark:Q,floating:M,amount:we,dye:Ne,adaptive:fe,squircle:de});re.current={tint:De,blur:Me,covers:le,optics:W,restHeight:D,surfaced:oe,surfacedDark:Q,floating:M,amount:we,dye:Ne,adaptive:fe,squircle:de};let $e=Zt(null);An(()=>$e.current?.(),[e,De,Me,le,W,D,oe,Q,M,we,Ne,fe,de]);let mt=Zt(null),tn=Zt(L);tn.current=L;let Bt=Zt(null),vn=Zt(e);An(()=>{let nt=vn.current;vn.current=e,nt!==e&&nt!=="none"&&e!=="none"&&Bt.current?.()},[e]);let un=Zt(v);return An(()=>{Object.is(un.current,v)||(un.current=v,mt.current?.())},[v]),An(()=>{let nt=Tt.current,P=nt?.parentElement,nn=nt?.getContext("2d"),Fe=f?null:aa();if(!nt||!P||!nn||!Fe)return;let At=t==="clear",H=0,Y=0,qt=!1,fn=null,pt=null,gt=[1,1,1],Ct=[[1,1,1],[1,1,1]],bt=null,E=1,mn=null,It=!1,tt,St=1,pn=!1,Kt=!1,Et=!1,cn=!1,an=!1,F={canvas:document.createElement("canvas"),ctx:null,key:"",at:0,stale:!0,fill:"",size:"",lx:0,ly:0,sx:0,sy:0,pinned:[],painted:[],pins:[],rigid:!1,ex:0,ey:0,a:1,d:1,e:0,f:0,box:{left:0,top:0,right:0,bottom:0},read:"",scrolled:!1,timer:0,near:void 0},Te={x:0,v:0},ge={x:0,v:0},qe={x:0,v:0},on={x:1,v:0},We={x:0,v:0},Be=[],yn=[],$n=(G,Ie,Ve,ve)=>{let jt=`${Ie.toFixed(1)}|${Ve.toFixed(3)}|${ve.toFixed(3)}`;if(yn[G]===jt)return;yn[G]=jt;let ct=Be[G].el.style;ct.setProperty("--glass-drop-x",`${Ie.toFixed(1)}px`),ct.setProperty("--glass-drop-size",Ve.toFixed(3)),ct.setProperty("--glass-drop-out",ve.toFixed(3))},k=0,O=0,B=0,X=0,j=[],Ee=0,ee=0,he=0,ze=!1,Rt=()=>{ze=!1,cn?(ge.v+=Wa.x,qe.v+=Wa.y):he=Yo},ke=0,at=0,lt="",Ut="",Lt="",Ht=0,Vt=G=>{lt!==G&&(lt=G,G?P.style.setProperty("--glass-bend",G):P.style.removeProperty("--glass-bend"))},xt=()=>1+2*Lr/Math.max(H,1),ut=0,gn=null,kt=0,ra=G=>{G||gn===null?(clearTimeout(kt),kt=0,gn===null&&(ut=G?1:0),gn!==(G?1:0)&&(G||gn!==null)&&(Ce.dirty=!0),gn=G?1:0,G&&Fe.wake()):gn&&!kt&&(kt=window.setTimeout(()=>{kt=0,gn=0,Fe.wake()},Sa.after))},Jt=null,Ta="",qn=0,sa=0,ia=!1,Vn=G=>{clearTimeout(sa);let Ie=performance.now(),Ve=qn+Br-Ie;if(Ve>0){sa=window.setTimeout(()=>Vn(G),Ve);return}qn=Ie;let ve=Jt&&Ho(F.canvas,{x:G.x,y:G.y,w:H*G.a,h:Y*G.d},G.a,F.fill);!ve||!Jt?.read(ve)||(ia=!0,Ce.dirty=!0,Fe.wake())},Ca=()=>{let G=tt&&ro(tt.color,tt.alpha),Ie=G?G==="light"?"dark":"light":Jt?.tone()??(It?"dark":"light");P.dataset.glassTone!==Ie&&(P.dataset.glassTone=Ie)},Ce={canvas:nt,ctx:nn,dirty:!0,visible:!1,button:s,flash:m,pull:C&&s,grow:1,step:(G,Ie)=>{let Ve=gn??0,ve=ut!==Ve;ve&&(ut+=(Ve-ut)*Math.min(1,G*(Ve?Sa.in:Sa.out)),(Ie||Math.abs(Ve-ut)<.004)&&(ut=Ve,Ce.dirty=!0));let jt=!!Jt?.step(G,Ie);if(Jt&&(jt||ia)&&(Ca(),Ce.dirty=!0),ia=jt,Ie){Te.x=ge.x=qe.x=Te.v=ge.v=qe.v=0,We.x=qt&&ae.current==="apart"?1:0,We.v=0;for(let R of j)R.x=We.x,R.v=0;return Ee=We.x?0:1,at=cn?1:0,ee=he=ke=0,ze=!1,Vt(""),on.x=1,Ce.grow=1,St!==1&&(Ce.dirty=!0),St=1,!1}let ct=ee>0;ee=Math.max(0,ee-G);let Pt=he>0;he=Math.max(0,he-G);let rn=cn||ct||Pt?1:0,Mn=Et||s&&Ce.held===!0||ct,zn=Mn?Math.min(_o,xt()):rn?Math.min(Rr,xt()):1,Yn=ft(Te,Mn?1:0,zt.press,G),n=ft(ge,rn,zt.hoverX,G),a=ft(qe,rn,zt.hoverY,G),u=ft(on,zn,zt.press,G),c=ae.current==="apart"&&Ce.visible&&!Et,b=Be.length>0,d=qt?ft(We,c?1:0,b?c?zt.budBody:zt.budIn:c?zt.dropletOut:zt.dropletIn,G):!1;X=b&&c?X+G:0;for(let R=0;R<Be.length;R++){let A=c&&X>=hn.wait+(R?hn.lead+(R-1)*hn.stagger:0);(ft(j[R]??={x:0,v:0},A?1:0,A?zt.budOut:zt.budIn,G)||c&&!A)&&(d=!0)}Ee=U(Ee+(c?-1:1)*G*12),ze&&(c||We.x<jo)&&Rt(),ke=U(ke+((ct?1:0)-ke)*Math.min(1,G*(ct?Ea.in:Ea.out))),!ct&&ke<.004&&(ke=0),at=U(at+(rn-at)*Math.min(1,G*(rn>at?Ea.even:Ea.back)));let o=ke*Ea.amount*2*$o;Vt(ke?`${(1+o*(ge.x-at)*Y/Math.max(H,1)).toFixed(4)} ${(1+o*(qe.x-at)).toFixed(4)}`:""),Ce.grow=on.x;let T=1-St>.004;return St=T?St+(1-St)*Math.min(1,G*14):1,Yn||n||a||u||d||ct||Pt||ze||ke>0||T||ve||jt||At&&h&&Ce.visible},lens:G=>{if(G){H=P.offsetWidth,Y=P.offsetHeight;let Le=getComputedStyle(P),Dt=Se=>Se.endsWith("%")?Math.min(H,Y)*parseFloat(Se)/100:parseFloat(Se)||0,Ge=Dt(Le.borderTopLeftRadius);fn=Ge>=Math.min(H,Y)/2-.5?null:Ge;let ye=[Ge,Dt(Le.borderTopRightRadius),Dt(Le.borderBottomRightRadius),Dt(Le.borderBottomLeftRadius)];pt=fn!==null&&ye.some(Se=>Math.abs(Se-Ge)>.01)?ye:null;let st=qt,Ke=ae.current==="none"?[]:[...P.children].filter(Se=>Se.hasAttribute("data-glass-drop"));qt=Ke.length>0;let Je=Ke.length===1?Ke[0].dataset.glassDrop:"",Mt=Je==="above"||Je==="beside";Be=Ke.length>1||Mt?Ke.map(Se=>({x:Se.offsetLeft+P.clientLeft+Se.offsetWidth/2-H/2,y:Se.offsetTop+P.clientTop+Se.offsetHeight/2-Y/2,r:Se.offsetWidth/2,el:Se})).sort((Se,Ae)=>Se.x-Ae.x).slice(0,4):[],yn.length=0,k=Be.length>1?Math.max(0,H/2-(Be[0].x-Be[0].r-Math.max(0,Be[1].x-Be[1].r-Be[0].x-Be[0].r))):0,O=Je==="above"?Math.max(0,-Y/2-(Be[0].y-Be[0].r)):0,B=Je!=="beside"?0:Be[0].x<0?-Math.max(0,-H/2-(Be[0].x-Be[0].r)):Math.max(0,Be[0].x+Be[0].r-H/2),qt!==st&&Fe.wake();let bn=Fe.resolveColor(wa(P.parentElement));if(gt=[bn[0],bn[1],bn[2]],At){let Se=re.current.optics,Ae=.2126*gt[0]+.7152*gt[1]+.0722*gt[2],dt=Se?.tintColor||getComputedStyle(P).getPropertyValue("--glass-tint").trim()||(Ae>.5?"":Se?.dark?.tintColor??""),ht=dt?Fe.resolveColor(dt):null,_e=ht?[ht[0],ht[1],ht[2]]:Ae>.5?[1,1,1]:[0,0,0];It=(.2126*_e[0]+.7152*_e[1]+.0722*_e[2]>.5?"light":"dark")==="dark";let{dye:Pe,adaptive:K,surfaced:Ye}=re.current,et=Pe?Fe.resolveColor(Pe):null;tt=et?{color:[et[0],et[1],et[2]],alpha:et[3]}:void 0;let it=K?`${Ye}:${It}`:"";it!==Ta&&(Ta=it,Jt=it?Wo(Ye==="clear",It):null,it&&(F.stale=!0),qn=0),Ca(),Ct=[_e,_e];let be=It?{...Se,...Se?.dark}:Se,Ft=be?.borderColor&&(be.borderAlpha??0)>0?Fe.resolveColor(be.borderColor):null;bt=Ft?[[Ft[0],Ft[1],Ft[2]],[Ft[0],Ft[1],Ft[2]]]:null,E=Ft?U((be?.borderAlpha??0)*Ft[3]):1;let $t=(be?.outlineAlpha??0)>0?Fe.resolveColor(be?.outlineColor||"#000000"):null;mn=$t?{color:[$t[0],$t[1],$t[2]],alpha:U((be?.outlineAlpha??0)*$t[3])}:null,St=1,Kt=!0}else{let Se="glassReady"in P.dataset,Ae=P.style.transition;P.style.transition="none",Se&&delete P.dataset.glassReady;let dt=getComputedStyle(P),ht=Fe.resolveColor(dt.backgroundColor),_e=dt.borderTopStyle==="solid"&&parseFloat(dt.borderTopWidth)||0,x=Fe.resolveColor(dt.borderTopColor),Pe=dt.backgroundImage!=="none"||dt.borderTopStyle!=="solid"&&dt.borderTopStyle!=="none";Se&&(P.dataset.glassReady="",getComputedStyle(P).backgroundColor),P.style.transition=Ae;let K=_n(gt,[ht[0],ht[1],ht[2]],ht[3]),Ye=_e>0&&x[3]>.02?_n(K,[x[0],x[1],x[2]],x[3]):null;pn=Pe||ht[3]<.02&&!Ye;let et=Kt?_n(Ct[0],Ct[1],St):K,it=Kt&&bt?_n(bt[0],bt[1],St):Ye??K,be=Kt&&(et.some((Ft,$t)=>Math.abs(Ft-K[$t])>.004)||!!bt!=!!Ye);Ct=[et,K],bt=Ye?[it,Ye]:null,St=be?0:1,Kt=!0,be&&Fe.wake()}}if(H<2||Y<2)return null;if(pn)return an&&(an=!1,delete P.dataset.glassReady),null;let Ie=U(Te.x,-.12,1.15),Ve=Math.max(.5,on.x),ve=pe(1,Math.min(_o,xt()),Ie)/Ve,jt=Y*$o/Ve,ct=Be.length>0,Pt=qt?U(We.x,0,ct?1.2:1.06):0,rn=ct?k*Pt:Y*(1+Fr)*Pt,Mn=O*(1-Pt),zn=Math.abs(B)*(1-Pt),Yn=Math.sign(B),n=Math.max(1,re.current.restHeight??Y),a=Y/2*ve+jt*qe.x,u=(H/2-Y/2)*ve+jt*pe(ge.x-qe.x,ge.x*.5,dn(0,.15,Pt)),c=ct?Math.ceil((Be[Be.length-1].x-(H/2-k))*hn.overshoot)+2:0,b=Math.max(H/2*ve+jt*ge.x,!ct&&Pt>.001?u+a:0),d=Ce.pulled?.sx??1,o=Ce.pulled?.sy??1,T=Ht>0?Ht:d===1&&o===1?0:Math.max(H,Y)<=Ue.smallUntil?Ue.smallStretchMax:Ue.stretchMax,R=s?Math.ceil(Za(Y)/4)+3:0,A=re.current.optics,$=(A?.shadow??1)>0,q=(s?34:34*.6)*Math.max(.05,A?.shadowSoftness??1)*1.5,p=((s?22:22*.5)*Math.max(0,A?.shadowOffset??1)*1.6+q)/na,I=$&&(A?.shadowSoftness??1)>1?Math.ceil(n*q/na)+8:0,te=A?.bendMode!=="bezel"?0:A.bendDepth===void 0?Math.min(.3*Math.min(H,Y),36):U(A.bendDepth)*Math.min(H,Y)/2,z=te>0?{depth:te,bend:(A?.refraction??2)*.5*te,zoom:A?.zoom,split:.2*Math.max(0,A?.dispersion??.6),shine:A?.rimShine}:void 0,Oe=z&&z.bend<0?Math.ceil(-z.bend)+2:0,Qe=It?re.current.surfacedDark:re.current.surfaced,ne=Qe&&Qe!=="liquid"?Ha(Qe,H,n,It,re.current.floating,re.current.amount):void 0;ne&&re.current.squircle&&(ne.squircle=!0,ne.tint=tt,Jt?.apply(ne,tt&&ro(tt.color,tt.alpha)));let Xe=ne?Math.ceil(2.5*Math.max(Cn.frost,ne.frost??0,ne.shadow.sigma))+2:0,ot=!ne&&A?.frame?Xo(It):void 0,rt=ot?He?14:26:0,wt=Le=>Math.max(8,Xe,rt,Math.ceil(b*(1+Le)-H/2+2),R,c,I,Oe,B?Math.ceil(Math.abs(B))+10:0),ue=Le=>Math.max(10,Xe,rt,Math.ceil(a*(1+Le)-Y/2+2),R,Math.ceil(I/3),Oe,O?Math.ceil(O)+10:0),se=wt(T),Sn=ue(T),Gt=Math.max(ne?Xe+ne.shadow.y:$?Math.round(n*Math.max(.8,p+.08)+4)+(I?8:0):Sn,Oe),vt=Sn+(Z>0||me>0?(so-(Math.ceil(Y)+Sn+Gt)%so)%so:0),In=T?{x:se-wt(0),top:Sn-ue(0)}:void 0,yt=Z>0&&!He?(io-(Math.ceil(H)+2*se)%io)%io:0,Re=`${se+H/2}px ${vt+Y/2}px`,je=d===1&&o===1?"":`${(1/d).toFixed(6)} ${(1/o).toFixed(6)}`;(je!==Ut||je&&Re!==Lt)&&(nt.style.transformOrigin=Lt=Re,nt.style.scale=Ut=je);let sn=P.getBoundingClientRect(),Xt=U(Te.x),Fn=n/na,jn=pe(na*.42,62,Xt),ca=fn===null?999:fn*(a/(Y/2)),La=pt?pt.map(Le=>Le*(a/(Y/2))):void 0,{optics:ce,covers:Fa}=re.current,Ze=Fa||ne?.kitLight!==void 0?ut:0,Qt=Ze?pe(re.current.tint,Math.max(re.current.tint,Sa.tint),Ze):re.current.tint,da=Ze?pe(re.current.blur,Math.max(re.current.blur,Sa.blur),Ze):re.current.blur,_t=U(It?ce?.dark?.tint??Qt:Qt);ne?.kitLight!==void 0&&(ne.kitLight=_t);let ha=Math.max(U(ce?.light??1,0,3),1e-4),Ba=Y*.34*o*dn(0,.15,Pt)*(1-dn(.8,1,Pt)),fa=Math.hypot(a*o,rn*ve*d/2)-a*o,ma=ct?Be.flatMap((Le,Dt)=>{let Ge=Math.min(j[Dt]?.x??0,1+hn.overshoot),ye=pe(hn.seed,1,dn(0,Math.min(1,hn.grown+Dt*hn.grownStep),Ge)),st=pe(pe(Be[0].x,Le.x,U(hn.from)),Le.x,Ge);if($n(Dt,st-Le.x,ye,U(Ge)),Ge<=.001)return[];let Ke=n*hn.softness*dn(0,.15,Ge)*(1-dn(.8,1,Ge));return[{x:st,y:Le.y+Mn/2,r:Le.r*ye,k:Ke*(1-.6*Ee)}]}):void 0;return{left:-se-P.clientLeft,top:-vt-P.clientTop,width:H+2*se+yt,height:Y+vt+Gt,room:In,unit:Fn,cx:se+H/2,cy:vt+Y/2-Mn/2,hx:((H/2-rn/2)*ve+jt*ge.x)*d+zn/2,hy:a*o+Mn/2,radius:ca,corners:La,bodyX:-rn/2*ve*d+Yn*zn/2,droplets:ma,droplet:!ct&&Pt>.001?{x:u*d,r:a*o,k:pe(Ba,Math.min(Ba,4*fa),Ee)}:void 0,bevel:(fn===null?jn:Math.min(jn,ca/Fn*1.2))*Math.max(.05,ce?.bevel??1),band:fn===null||qt?void 0:jn*.35*Math.max(.05,ce?.bendDepth??1),face:ne,frame:ot,shadow:.12*pe(.55,1,Xt)*Math.max(0,ce?.shadow??1)/ha,shadowSoftness:34*pe(.6,1,Xt)*Math.max(.05,ce?.shadowSoftness??1),shadowOffset:22*pe(.5,1,Xt)*Math.max(0,ce?.shadowOffset??1),shadowFlush:ce?.shadowFlush,strength:ha,tune:ce&&{rim:ce.rim,rimWidth:ce.rimWidth,fresnel:ce.fresnel,inner:ce.inner,reflection:ce.reflection,caustic:ce.caustic,mirror:ce.mirror,bendCurve:ce.bendCurve,bendDepth:ce.bendDepth,saturation:ce.saturation,frostEdge:ce.frostEdge},color:_n(Ct[0],Ct[1],St),border:bt?_n(bt[0],bt[1],St):void 0,borderAlpha:At?E:void 0,borderWidth:At?ce?.borderWidth:void 0,outline:At&&mn?{...mn,width:Math.max(0,ce?.outlineWidth??1)}:void 0,surface:gt,edgeClear:.2,cursorLight:ce?.cursorLight??!0,pointerLight:ce?.pointerLight??!0,reflection:At?{height:n,live:h,paint:(Le,Dt)=>{let Ge=P.getBoundingClientRect(),ye={left:Ge.left+(Ge.width-H)/2-se,top:Ge.top+(Ge.height-Y)/2-vt,width:H+2*se+yt,height:Y+vt+Gt};Na(Le,(i?P.closest(i):null)??document.body,ye,Dt,{skip:st=>st===P||st.hasAttribute("data-glass-skip")||!!y&&st.matches(y),onStale:Yt})}}:void 0,refraction:At?{paint:Le=>{Le.translate(se,vt);let Dt=Ia(gt),Ge=Dt!==F.fill;F.fill=Dt,Le.fillStyle=Dt,Le.fillRect(-se,-vt,H+2*se+yt,Y+vt+Gt);let ye=(i?P.closest(i):null)??document.body,st=P.getBoundingClientRect(),Ke=st.left+(st.width-H)/2,Je=st.top+(st.height-Y)/2,Mt=Le.canvas,bn=`${Mt.width}:${Mt.height}:${Math.round(Ke*2)}:${Math.round(Je*2)}:${Math.round(scrollX)}:${Math.round(scrollY)}`,Se=performance.now();F.ctx||(F.ctx=F.canvas.getContext("2d"));let Ae={left:Ke-se,top:Je-vt,right:Ke+H+se,bottom:Je+Y+Gt},dt=Ke-F.lx+scrollX-F.sx,ht=Je-F.ly+scrollY-F.sy,_e=F.pinned.filter(Ot=>{let ln=Ot.getBoundingClientRect();return ln.width>0&&ln.height>0&&ln.right>Ae.left&&ln.left<Ae.right&&ln.bottom>Ae.top&&ln.top<Ae.bottom}),x=scrollX===F.sx&&scrollY===F.sy?_e.every(Ot=>F.painted.includes(Ot)):F.rigid&&!_e.length&&!F.pins.some(Ot=>Ot.right>dt-se&&Ot.left<dt+H+se&&Ot.bottom>ht-vt&&Ot.top<ht+Y+Gt),Pe=!h&&x&&F.size===`${Mt.width}:${Mt.height}`&&Math.abs(dt)<.05&&Math.abs(ht)<.05,K=Le.getTransform(),Ye=bn!==F.key,et=!h&&F.ex+F.ey>0&&x&&K.a===F.a&&K.d===F.d&&dt-se>F.box.left-.05&&ht-vt>F.box.top-.05&&dt+H+se<F.box.right+.05&&ht+Y+Gt<F.box.bottom+.05,it=F.scrolled;F.scrolled=!1,F.near!==Ce.near&&(F.near=Ce.near,F.stale=!0);let be=Se-F.at>(h?12:120),Ft=Pe&&it,$t=!!F.ctx&&(F.stale||(et?Ge:Ye&&!Pe||be&&!Ft));if(clearTimeout(F.timer),F.timer=0,F.ctx&&$t){F.stale=!1,F.key=bn,F.at=Se,F.size=`${Mt.width}:${Mt.height}`,F.lx=Ke,F.ly=Je,F.sx=scrollX,F.sy=scrollY;let Ot=h?0:Z,ln=h?0:me,pa=Math.round(Ot*K.a),ga=Math.round(ln*K.d);F.ex=pa,F.ey=ga,F.a=K.a,F.d=K.d,F.e=K.e,F.f=K.f,F.box={left:-se-Ot,top:-vt-ln,right:H+se+Ot,bottom:Y+Gt+ln};let rr={left:Ae.left-Ot,top:Ae.top-ln,right:Ae.right+Ot,bottom:Ae.bottom+ln};(F.canvas.width!==Mt.width+2*pa||F.canvas.height!==Mt.height+2*ga)&&(F.canvas.width=Mt.width+2*pa,F.canvas.height=Mt.height+2*ga);let Aa=F.ctx;Aa.setTransform(1,0,0,1,0,0),Aa.clearRect(0,0,F.canvas.width,F.canvas.height),Aa.setTransform(K.a,K.b,K.c,K.d,K.e+pa,K.f+ga);let Kn={pinned:[],touched:!1,loose:!1,text:!1,within:{left:Ke,top:Je,right:Ke+H,bottom:Je+Y}};ta(Aa,ye,{origin:{left:Ke,top:Je},region:rr,pinnedIn:Ae,skip:Un=>Un===P||Un.hasAttribute("data-glass-skip")||!!Ce.near?.includes(Un)||!!y&&Un.matches(y),onStale:()=>{F.stale=!0,Ce.dirty=!0,Fe.wake()},found:Kn}),(re.current.covers||re.current.surfaced==="hybrid")&&ra(Kn.text),Jt&&Vn({x:K.e+pa,y:K.f+ga,a:K.a,d:K.d}),F.pinned=Kn.pinned,F.rigid=!Kn.loose,F.painted=[],F.pins=[];for(let Un of Kn.touched?Kn.pinned:[]){let xn=Un.getBoundingClientRect();xn.width>0&&xn.height>0&&xn.right>Ae.left&&xn.left<Ae.right&&xn.bottom>Ae.top&&xn.top<Ae.bottom&&(F.painted.push(Un),F.pins.push({left:xn.left-Ke,top:xn.top-Je,right:xn.right-Ke,bottom:xn.bottom-Je}))}}Le.save(),Le.setTransform(1,0,0,1,0,0);let Bn=et&&!$t,co=Bn?-Math.round(F.ex+F.a*dt+F.e-K.e):-F.ex,ho=Bn?-Math.round(F.ey+F.d*ht+F.f-K.f):-F.ey;Le.drawImage(F.canvas,co,ho),Le.restore(),(Bn?!Pe||!it&&Se-F.at>Xa.after:Ft&&be&&!$t)&&Ar(Ot=>F.timer=Ot,()=>{F.stale=!0,Ce.repaint=!0,Fe.wake()});let fo=`${Mt.width}:${Mt.height}:${co}:${ho}`,mo=fo!==F.read;return F.read=fo,Bn&&mo&&(Jo=Se),$t||Ge||mo},refract:pe(44,37,Xt)*Math.max(0,ce?.refraction??1),magnify:Math.max(0,ce?.magnify??0),dispersion:Math.max(0,ce?.dispersion??.12),blurCenter:Math.max(0,ce?.clearBlur??.35),blurEdge:Math.max(0,ce?.clearBlurEdge??2.2),frost:ne?0:_t,blur:ne?ne.frost??Cn.frost:da,blurMix:ce?.frostMix,radial:ce?.bendMode==="radial"?.065*Math.max(0,ce?.refraction??1):void 0,bezel:z}:void 0,screenX:sn.left+sn.width/2,screenY:sn.top+sn.height/2,scale:sn.width/Math.max(H*d,.001)}},drawn:()=>{an||(an=!0,P.dataset.glassReady="")},lost:()=>{delete P.dataset.glassReady,Ce.grow=1}},Rn=()=>P.matches(":disabled, [aria-disabled='true']"),Yt=()=>{Ce.dirty=!0,Fe.wake()};$e.current=Yt,Bt.current=()=>{!s||P.matches(":disabled")||(qt&&ae.current==="merged"&&We.x>=jo?ze=!0:Rt(),Yt())},mt.current=()=>{!s||P.matches(":disabled")||(cn&&(ge.v+=Wa.x,qe.v+=Wa.y),ee=Math.max(0,tn.current??Yo),Fe.light(Ce),Yt())},qo.set(P,()=>{Fe.light(Ce),Yt()}),Vo.set(P,(G,Ie,Ve)=>{Ht!==Ve&&(Ce.dirty=!0),Ht=Ve,Ce.pulled={x:0,y:0,sx:G,sy:Ie},Ce.repaint=!0,Fe.wake()});let la=()=>{qo.delete(P),Vo.delete(P)},Ln=()=>{!s||Rn()||(Et=!0,Fe.wake())},Pn=()=>{Et=!1,Fe.wake()},Gn=G=>{!s||G.pointerType!=="mouse"||Rn()||(cn=!0,Yt())},Dn=()=>{Et=!1,cn=!1,Yt()},Wt=(w?P.closest(w):null)??P;Wt!==P&&(Ce.pressArea=Wt),Wt.addEventListener("pointerdown",Ln),Wt.addEventListener("pointerup",Pn),Wt.addEventListener("pointercancel",Pn),Wt.addEventListener("pointerenter",Gn),Wt.addEventListener("pointerleave",Dn);let ua=new IntersectionObserver(([G])=>{Ce.visible=G.isIntersecting,Yt()});ua.observe(P);let On=new ResizeObserver(Yt);On.observe(P),P.addEventListener("glass-measure",Yt);let Nn=new MutationObserver(Yt);Nn.observe(P,{childList:!0,attributes:!0,attributeFilter:["class","disabled","aria-pressed","aria-checked","aria-selected","aria-expanded","data-state"]});let Ra=G=>{let Ie=G.target instanceof Element?G.target:null;if(!Ie)F.scrolled=!0;else if(Ie.contains(P))F.stale=!0;else{let Ve=Ie.getBoundingClientRect(),ve=nt.getBoundingClientRect();if(!(Ve.right>ve.left&&Ve.left<ve.right&&Ve.bottom>ve.top&&Ve.top<ve.bottom))return}Ce.repaint=!0,Fe.wake()};return At&&addEventListener("scroll",Ra,{passive:!0,capture:!0}),Fe.add(Ce),()=>{Fe.remove(Ce),clearTimeout(F.timer),clearTimeout(kt),clearTimeout(sa),nn.clearRect(0,0,nt.width,nt.height),ua.disconnect(),On.disconnect(),P.removeEventListener("glass-measure",Yt),Nn.disconnect(),removeEventListener("scroll",Ra,{capture:!0}),Wt.removeEventListener("pointerdown",Ln),Wt.removeEventListener("pointerup",Pn),Wt.removeEventListener("pointercancel",Pn),Wt.removeEventListener("pointerenter",Gn),Wt.removeEventListener("pointerleave",Dn),delete P.dataset.glassReady,delete P.dataset.glassTone,P.style.removeProperty("--glass-bend");for(let G of Be)for(let Ie of["--glass-drop-x","--glass-drop-size","--glass-drop-out"])G.el.style.removeProperty(Ie);nt.style.scale="",$e.current=null,mt.current=null,Bt.current=null,la()}},[t,i,h,Z,me,He,y,w,f,s,m,C]),Ga(ba,{children:[En(lo,{}),En("canvas",{ref:Tt,"aria-hidden":!0,style:{position:"absolute",zIndex:-1,maxWidth:"none",pointerEvents:"none",width:0,height:0}})]})}var uo=80,_a=uo*1.35/120,Gr=.12,Dr=.35,Or=100,Nr=80;function Zo(t,e,r){let l=getComputedStyle(t).borderTopLeftRadius;return l.endsWith("%")?Math.min(e,r)*parseFloat(l)/100:parseFloat(l)||0}var er=new WeakMap;function tr(t,e,r,l,i,h,g,y){let w=er.get(e);w||er.set(e,w=new Map);let f=w.get(r);if(!f){let s=e.cloneNode(!0);s.removeAttribute("class"),s.setAttribute("xmlns","http://www.w3.org/2000/svg"),s.setAttribute("width",String(h)),s.setAttribute("height",String(g)),s.style.color=r,f=new Image,f.onload=y,f.src=`data:image/svg+xml;charset=utf-8,${encodeURIComponent(new XMLSerializer().serializeToString(s))}`,w.set(r,f)}f.complete&&f.naturalWidth&&t.drawImage(f,l,i,h,g)}var nr=t=>!!t&&t!=="transparent"&&!/rgba\(.*,\s*0\)$/.test(t)&&!/\/\s*0\)$/.test(t);function ar(t,e,r,l,i,h){let g=r.getBoundingClientRect(),y;try{y=Intl.getCanonicalLocales(document.documentElement.lang)[0]}catch{}let w=f=>{if(f instanceof HTMLCanvasElement||f.hasAttribute("data-glass-highlight"))return;let s=getComputedStyle(f);if(s.display==="none"||s.visibility==="hidden")return;let m=f.getBoundingClientRect(),v=m.left-g.left,L=m.top-g.top;if(f instanceof SVGSVGElement){if(m.width<1||m.height<1)return;tr(t,f,i(s.color),v,L,m.width,m.height,h),tr(e,f,l,v,L,m.width,m.height,h);return}if(s.display!=="contents"&&m.width>1&&m.height>1){let C=Math.min(parseFloat(s.borderTopLeftRadius)||0,m.width/2,m.height/2);nr(s.backgroundColor)&&(t.beginPath(),t.roundRect(v,L,m.width,m.height,C),t.fillStyle=s.backgroundColor,t.fill());let D=parseFloat(s.borderTopWidth)||0;D>0&&s.borderTopStyle!=="none"&&nr(s.borderTopColor)&&(t.beginPath(),t.roundRect(v+D/2,L+D/2,m.width-D,m.height-D,Math.max(0,C-D/2)),t.lineWidth=D,t.strokeStyle=s.borderTopColor,t.stroke())}for(let C of f.childNodes)if(C instanceof Element)w(C);else if(C.nodeType===Node.TEXT_NODE&&C.textContent?.trim()){let D=document.createRange();D.selectNodeContents(C);let W=D.getBoundingClientRect();if(W.width<1)continue;let V=C.textContent.trim(),J=s.textTransform==="uppercase"?V.toLocaleUpperCase(y):s.textTransform==="lowercase"?V.toLocaleLowerCase(y):V;for(let[S,M]of[[t,i(s.color)],[e,l]]){S.font=`${s.fontStyle} ${s.fontWeight} ${s.fontSize} ${s.fontFamily}`,S.letterSpacing=s.letterSpacing==="normal"?"0px":s.letterSpacing,S.textAlign="left",S.textBaseline="alphabetic";let _=S.measureText(J);S.fillStyle=M,S.fillText(J,W.left-g.left,W.top-g.top+(W.height-_.fontBoundingBoxAscent-_.fontBoundingBoxDescent)/2+_.fontBoundingBoxAscent)}}};w(r)}function or({value:t,orientation:e,disabled:r=!1,surface:l}){let i=Ua(l),h=i!=="liquid",g=i==="frosted",y=Zt(null),w=Zt(null);return An(()=>{let f=y.current,s=f?.parentElement,m=f?.getContext("2d"),v=r?null:aa();if(!f||!s||!m||!v)return;let L=window.matchMedia("(prefers-reduced-motion: reduce)"),C=null,D=!1,W=!1,V=!1,J=-1,S=!1,M=null,_=null,N=!1,oe=!1,Q=0,ie=0,we=null,Ne=[0,0,0],fe=[1,1,1],de="white",De=[1,1,1],Me=k=>{let[O,B,X]=k.map(j=>j<=.04045?j/12.92:((j+.055)/1.055)**2.4);return .2126*O+.7152*B+.0722*X},le=k=>{let O=v.resolveColor(k),B=Me([0,1,2].map(j=>pe(De[j],O[j],O[3]))),X=Me(De);return(Math.max(B,X)+.05)/(Math.min(B,X)+.05)},Tt=k=>le(de)>=le(k)?de:k,ae={x:0,v:0},Z={x:0,v:0},me={x:0,v:0},He={x:0,v:0},re={x:0,v:0},$e={x:0,v:0},mt={x:1,v:0},tn=k=>{ae.x=k.x,Z.x=k.y,me.x=k.w,He.x=k.h,re.x=k.r??Math.min(k.w,k.h)/2,ae.v=Z.v=me.v=He.v=re.v=0},Bt=()=>[...s.querySelectorAll('[role="radio"], [role="tab"]')].map(k=>{let O=s.getBoundingClientRect(),B=k.getBoundingClientRect();return{el:k,x:B.left-O.left+B.width/2,y:B.top-O.top+B.height/2,w:B.width,h:B.height}}),vn=k=>k.length>=2&&Math.min(...k.map(O=>O.x+O.w/2))>Math.max(...k.map(O=>O.x-O.w/2))&&Math.max(...k.map(O=>O.y))-Math.min(...k.map(O=>O.y))>.5,un=()=>{if(e==="vertical"||e==="horizontal")W=e==="vertical";else{let k=s.getAttribute("aria-orientation")??s.getAttribute("data-orientation");W=k==="vertical"||k==="horizontal"?k==="vertical":vn(Bt())}s.style.touchAction=W?"pan-x":"pan-y"},nt=(k,O,B,X,j)=>{if(W){let ee=B.map(he=>he.y);return{x:X.x,y:U(O,Math.min(...ee),Math.max(...ee)),w:X.w,h:X.h,r:j}}let Ee=B.map(ee=>ee.x);return{x:U(k,Math.min(...Ee),Math.max(...Ee)),y:X.y,w:X.w,h:X.h,r:j}},P=(k,O,B=Bt())=>{let X=W&&vn(B),j=null,Ee=1/0;for(let ee of B){let he=W?Math.abs(ee.y-O)+(X?0:Math.max(0,Math.abs(ee.x-k)-ee.w/2)*4):Math.abs(ee.x-k)+Math.abs(ee.y-O)*4;he<Ee&&(Ee=he,j=ee)}return j},nn=()=>{D=!1,$e.x=$e.v=0,N=oe=!1,mt.x=1,mt.v=0,we?.cancel(),we=null,C&&tn(C),delete s.dataset.glassMoving,delete s.dataset.glassTraveling,pt.dirty=!0,setTimeout(()=>{let k=s.querySelector("[data-glass-highlight]")?.parentElement;!D&&k&&(de=getComputedStyle(k).color)},400)},Fe=!1,At=()=>{D||!C||(tn(C),D=!0,H.stale=!0)},H={canvas:document.createElement("canvas"),key:"",stale:!0},Y=document.createElement("canvas").getContext("2d"),qt=()=>{pt.dirty=!0,v.wake()},fn=(k,O,B,X)=>{let j=s.getBoundingClientRect(),Ee=s.offsetWidth+2*O.x,ee=s.offsetHeight+O.top+O.bottom,he=k.getTransform().a,ze={left:j.left-O.x,top:j.top-O.top},Rt=`${Math.round(ze.left)}:${Math.round(ze.top)}:${Ee}:${ee}:${he}`;if(H.stale||H.key!==Rt){H.stale=!1,H.key=Rt,H.canvas.width=Math.round(Ee*he),H.canvas.height=Math.round(ee*he);let lt=H.canvas.getContext("2d");lt.setTransform(he,0,0,he,0,0);let Ut=v.resolveColor(wa(s.parentElement));lt.fillStyle=Ia([Ut[0],Ut[1],Ut[2]]),lt.fillRect(0,0,Ee,ee),ta(lt,document.body,{origin:ze,region:{...ze,right:ze.left+Ee,bottom:ze.top+ee},skip:Lt=>Lt===s||Lt.hasAttribute("data-glass-skip"),onStale:()=>{H.stale=!0,qt()}})}k.drawImage(H.canvas,-O.x,-O.top,Ee,ee);let ke=s.querySelector(":scope > canvas");ke&&ke!==f&&ke.width>1&&k.drawImage(ke,parseFloat(ke.style.left),parseFloat(ke.style.top),parseFloat(ke.style.width),parseFloat(ke.style.height));let at=X<1&&s.querySelector("[data-glass-highlight]");at&&(k.globalAlpha=1-X,k.fillStyle=getComputedStyle(at).backgroundColor,k.fill(B),k.globalAlpha=1)},pt={canvas:f,ctx:m,dirty:!1,visible:!1,step:(k,O)=>{if(!D||!C)return!1;if(O)return nn(),!1;let B=C,X=M!==null||_!==null;if(X){let Ht=Bt(),Vt=M??ae.x,xt=_??Z.x,ut=P(Vt,xt,Ht);ut&&Ht.length&&(B=nt(Vt,xt,Ht,ut,C.r))}else N&&(B={x:ae.x,y:Z.x,w:me.x,h:He.x,r:C.r});let j=X?zt.drag:zt.slide,Ee=ft(ae,B.x,j,k),ee=ft(Z,B.y,j,k),he=ft(me,B.w,j,k),ze=ft(He,B.h,j,k),Rt=B.r!==null&&ft(re,B.r,j,k),ke=!X&&Math.hypot(ae.x-B.x,Z.x-B.y)>(W?C.h:C.w)*.06;Fe&&!ke&&!V&&!N&&!oe&&v.light(pt,{brief:!0}),Fe=ke;let at=V||ke||N;!at||oe?delete s.dataset.glassTraveling:"glassMoving"in s.dataset&&(s.dataset.glassTraveling="");let lt=ft($e,at?1:0,zt.press,k),Ut=ft(mt,oe?0:1,zt.press,k);if(oe&&mt.x<.02)return nn(),!1;let Lt=Ee||ee||he||ze||lt||Rt||Ut;return!Lt&&!V&&!N&&!v.lit(pt)&&nn(),Lt},lens:()=>{if(!D||!C)return null;let k=U(mt.x,0,1.15);if(k<.02)return null;let O=U($e.x,-.12,1.15),B=U($e.x),X=1-B,j=16,Ee=Math.max(C.h,He.x),ee=Math.round(Ee*.3+6),he=Math.round(Ee*1.1+8),ze=s.getBoundingClientRect(),Rt=He.x/uo*k,ke=1+Dr*O,at=me.x/2*(1+Gr*O)*k,lt=He.x/2*ke*k,Ut=pe(uo*.42,62*_a,B),Lt=C.r===null,Ht=Lt?999:Math.min(re.x*ke*k,at,lt);return{left:-j,top:-ee,width:s.offsetWidth+2*j,height:s.offsetHeight+ee+he,unit:Rt,cx:j+ae.x,cy:ee+Z.x,hx:at,hy:lt,radius:Ht,bodyX:0,bevel:Lt?Ut:Math.min(Ut,Ht/Rt*1.2),band:Lt?void 0:Ut*.35,shadow:.12*pe(.55,1,B),shadowSoftness:34*_a*pe(.6,1,B),shadowOffset:22*_a*pe(.5,1,B),strength:B,color:Ne,surface:fe,edgeClear:0,face:g?Ha(i,2*at,2*lt,s.dataset.glassTone==="dark"):void 0,refraction:{tab:g?{lift:Math.max(B,1e-4),size:Math.max(0,O),zoom:1+.16*Math.max(0,O),dark:s.dataset.glassTone==="dark",px:2*lt/78}:void 0,paint:(Vt,xt)=>{if(Vt.translate(j,ee),xt.translate(j,ee),h&&Y){let ut=new Path2D;ut.roundRect(ae.x-at,Z.x-lt,2*at,2*lt,Ht),fn(Vt,{x:j,top:ee,bottom:he},ut,B),ar(g?Y:Vt,xt,s,de,Tt,qt);return}ar(Vt,xt,s,de,Tt,()=>{pt.dirty=!0,v.wake()})},refract:pe(6,37,B)*_a*pe(.06,1,B),magnify:.12*B,dispersion:.12*B,blurCenter:h?.35*B:pe(.35,4,X),blurEdge:h?2.2*B:pe(2.2,4,X),frost:h?0:X},cursorLight:!0,pointerLight:!0,reflection:{height:Ee,paint:(Vt,xt)=>{Na(Vt,document.body,{left:ze.left-j,top:ze.top-ee,width:s.offsetWidth+2*j,height:s.offsetHeight+ee+he},xt,{skip:ut=>ut===f||ut.hasAttribute("data-glass-skip"),onStale:()=>{pt.dirty=!0,v.wake()}})}},screenX:ze.left+ae.x,screenY:ze.top+Z.x}},drawn:()=>{!D||"glassMoving"in s.dataset||(s.dataset.glassMoving="",s.dataset.glassTraveling="")},lost:()=>{clearTimeout(Q),clearTimeout(ie),V=!1,J=-1,M=_=null,nn()}},gt=()=>{let k=s.querySelector("[data-glass-highlight]"),O=k?.parentElement;if(!k||!O)return null;let B=s.getBoundingClientRect(),X=O.getBoundingClientRect();if(X.width<2||X.height<2)return null;let j=v.resolveColor(getComputedStyle(k).backgroundColor);Ne=[j[0],j[1],j[2]];let Ee=v.resolveColor(wa(s.parentElement));fe=[Ee[0],Ee[1],Ee[2]];let ee=v.resolveColor(getComputedStyle(s).backgroundColor);De=[pe(Ee[0],ee[0],ee[3]),pe(Ee[1],ee[1],ee[3]),pe(Ee[2],ee[2],ee[3])];let he=getComputedStyle(O);D||(de=he.color);let ze=Zo(k,X.width,X.height);(he.overflowX!=="visible"||he.overflowY!=="visible")&&(ze=Math.max(ze,Zo(O,X.width,X.height)));let Rt=X.width,ke=X.height;return{x:X.left-B.left+Rt/2,y:X.top-B.top+ke/2,w:Rt,h:ke,r:ze>=Math.min(Rt,ke)/2-.5?null:ze}},Ct=k=>{let O=de,B=C,X=gt();if(!(X&&B&&Math.abs(X.x-B.x)<.5&&Math.abs(X.y-B.y)<.5&&Math.abs(X.w-B.w)<.5&&Math.abs(X.h-B.h)<.5&&X.r===B.r)){if(N&&(N=oe=!1,clearTimeout(ie),we?.cancel(),we=null),!k||S||!X||!B||!pt.visible||L.matches){C=X,D&&!V&&nn();return}de=O,At(),C=X,v.wake()}};w.current=Ct,Ct(!1);let bt=0,E=0,mn=!1,It=k=>k.clientX-s.getBoundingClientRect().left,tt=k=>k.clientY-s.getBoundingClientRect().top,St=()=>{if(Q=0,!V||D||!C||!pt.visible)return;let k=Bt();if(!k.length)return;let O=M??bt,B=_??E,X=P(O,B,k);if(!X)return;tn(nt(O,B,k,X,C.r)),mt.x=mt.v=0,$e.x=1,$e.v=0,N=D=!0,M=O,_=B;let j=s.querySelector("[data-glass-highlight]");we=j?.animate([{opacity:getComputedStyle(j).opacity},{opacity:0}],{duration:140,easing:"ease-out",fill:"both"})??null,v.wake()},pn=()=>{ie=0,!(!N||V)&&(oe=!0,we?.reverse(),v.wake())},Kt=k=>{if(k.pointerId!==J)return;let O=It(k),B=tt(k);!mn&&Math.abs(W?B-E:O-bt)<4||(mn=!0,W?_=B:M=O,Q&&(clearTimeout(Q),St()),v.wake())},Et=k=>{if(k.pointerId===J){if(J=-1,removeEventListener("pointermove",Kt),removeEventListener("pointerup",Et),removeEventListener("pointercancel",Et),clearTimeout(Q),Q=0,V=!1,mn&&(M!==null||_!==null)&&k.type==="pointerup"){let O=P(M??ae.x,_??Z.x);O&&!O.el.querySelector("[data-glass-highlight]")?(O.el.dispatchEvent(new MouseEvent("mousedown",{bubbles:!0,cancelable:!0,button:0})),O.el.click()):N=!1}N&&(k.type==="pointercancel"?pn():ie=window.setTimeout(pn,Nr)),M=_=null,v.wake()}},cn=k=>{if(S=!1,k.button!==0||J!==-1||L.matches||!C||!pt.visible)return;let O=k.target instanceof Element?k.target.closest('[role="radio"], [role="tab"]'):null;if(!O)return;clearTimeout(Q),clearTimeout(ie),oe&&nn(),un(),V=!0,J=k.pointerId,mn=!1,bt=It(k),E=tt(k),!D&&!O.querySelector("[data-glass-highlight]")&&!O.matches(':disabled, [aria-disabled="true"], [data-disabled]')?Q=window.setTimeout(St,Or):At(),addEventListener("pointermove",Kt),addEventListener("pointerup",Et),addEventListener("pointercancel",Et),v.wake()},an=()=>{S=!0},F=k=>{J!==-1&&k.preventDefault()};s.addEventListener("pointerdown",cn),s.addEventListener("keydown",an,{capture:!0}),s.addEventListener("dragstart",F);let Te=s.style.touchAction;un();let ge=new MutationObserver(()=>un());ge.observe(s,{attributes:!0,attributeFilter:["aria-orientation","data-orientation"]});let qe="",on=0,We=()=>{if(!pt.visible||h)return;let k=s.getBoundingClientRect(),O=`${Math.round(k.left+scrollX)}:${Math.round(k.top+scrollY)}`;O!==qe&&(qe=O,s.toggleAttribute("data-glass-over-text",Ao(s)))},Be=k=>{k.target instanceof Element&&(qe=""),clearTimeout(on),on=window.setTimeout(We,120)};addEventListener("scroll",Be,{passive:!0,capture:!0});let yn=new IntersectionObserver(([k])=>{pt.visible=k.isIntersecting,We()});yn.observe(s);let $n=new ResizeObserver(()=>{qe="",We(),un(),D||Ct(!1)});return $n.observe(s),v.add(pt),g&&v.prepare(),()=>{v.remove(pt),m.clearRect(0,0,f.width,f.height),yn.disconnect(),clearTimeout(on),removeEventListener("scroll",Be,{capture:!0}),s.removeAttribute("data-glass-over-text"),$n.disconnect(),ge.disconnect(),s.removeEventListener("pointerdown",cn),s.removeEventListener("keydown",an,{capture:!0}),s.removeEventListener("dragstart",F),removeEventListener("pointermove",Kt),removeEventListener("pointerup",Et),removeEventListener("pointercancel",Et),clearTimeout(Q),clearTimeout(ie),we?.cancel(),s.style.touchAction=Te,w.current=null,delete s.dataset.glassMoving,delete s.dataset.glassTraveling}},[r,e,i]),An(()=>{w.current?.(!0)},[t]),Ga(ba,{children:[En(lo,{}),En("canvas",{ref:y,"aria-hidden":!0,style:{position:"absolute",zIndex:30,maxWidth:"none",pointerEvents:"none",width:0,height:0}})]})}var zr={bar:{surface:"frosted",floating:!0,swell:!1,except:".site-header",look:{amount:.3,color:"rgb(246 245 241 / .5)",adaptive:!0}},button:{material:"tinted",pull:!1,optics:{inner:.3,fresnel:.8,shadow:.8}},card:{surface:"clear",swell:!1,live:!0,backdrop:"[data-parade]",except:".service-row,.service-halt",look:{color:"rgb(253 252 248 / .7)",adaptive:!0}}};Xn.amount=xa.amount=.55;var ka=new Map;function Ir(t){let e=[...t.querySelectorAll("[role=tab],[role=radio]")],r=document.createElement("i"),l=()=>e.findIndex(g=>g.matches("[aria-selected=true],[aria-checked=true]"));r.dataset.glassHighlight="",e[l()]?.prepend(r);let i=$a(or,{value:l(),orientation:"horizontal"},t),h=new MutationObserver(()=>{let g=e[l()];g&&r.parentNode!==g&&(g.prepend(r),i.update({value:l()}))});return h.observe(t,{subtree:!0,attributeFilter:["aria-selected","aria-checked"]}),{update:i.update,remove(){h.disconnect(),i.remove(),r.remove()}}}function Ur(){for(let[t,e]of ka)e.remove(),delete t.dataset.glassHost;ka.clear()}function Hr(){if(!aa())return!1;for(let t of document.querySelectorAll("[data-glass]"))ka.has(t)||(t.dataset.glassHost="",ka.set(t,t.dataset.glass==="lens"?Ir(t):$a(Qo,zr[t.dataset.glass],t)));return!0}window.QuotaClockGlass={start:Hr,clear:Ur,tune:(t,e)=>ka.get(t)?.update(e)};})();
