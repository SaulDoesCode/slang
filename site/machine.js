(()=>{var C={"\u27EA":"fork","\xA6":"lane","\u27EB":"merge","\u2A1D":"join"},H={"[[":"fork","||":"lane","]]":"merge","||>":"join"},Q={fork:"\u27EA",lane:"\xA6",merge:"\u27EB",join:"\u2A1D"},k=class extends Error{constructor(e,t){super(e),this.at=t}};function ee(n){let e=0,t=n.length,a=[];for(;e<t;){let s=n[e];if(!s.m){a.push(s),e++;continue}if(s.m!=="fork")throw new k(`${Q[s.m]} outside a fork`,s.at);a.push(i())}return a;function i(){let s=n[e],l=s.line,o=[],_=!1;for(;e<t;){let d=n[e];if(d.m==="fork"){let f=r();o.push(f),l=f.endLine;continue}if(d.m==="join"){e++,_=!0;break}if(d.m)throw new k(`${Q[d.m]} outside a fork`,d.at);if(d.line!==l)break;o.push(d),e++}return{region:o,joined:_,at:s.at}}function r(){let s=n[e++],l=[[]],o=-1;for(;;){if(e>=t)throw new k("\u27EA without \u27EB",s.at);let _=n[e],d=l[l.length-1];if(_.m==="merge")return e++,{fork:l,label:s.label||"",at:s.at,endLine:_.line};if(_.m==="lane"){e++,l.push([]),o=-1;continue}if(_.m==="fork"){o<0&&(o=d.length),d.push(r());continue}if(_.m==="join"){if(o<0)throw new k("\u2A1D with no open fork",_.at);let f=d.splice(o);d.push({region:f,joined:!0,at:f[0].at}),o=-1,e++;continue}d.push(_),e++}}}function K(n){let e=new Map;for(let r of n){if(!r.fork)continue;let s=r.fork.length,l=e.get(r.label);if(l===void 0||l===1)e.set(r.label,s);else if(s!==1&&s!==l)throw new k(`this \u27EA has ${s} lanes where its set has ${l}`,r.at)}let t=[...e.keys()],a=[[]];for(let r of t){let s=[];for(let l of a)for(let o=0;o<e.get(r);o++)s.push([...l,o]);a=s}let i=[];for(let r of a){let s=[[]];for(let l of n){if(!l.fork){for(let f of s)f.push(l);continue}let o=l.fork.length===1?l.fork[0]:l.fork[r[t.indexOf(l.label)]],_=K(o),d=[];for(let f of s)for(let c of _)d.push(f.concat(c));s=d}i.push(...s)}return i}var ge="?!~$`#;:.@",de=["=","n","r","rc","rn","$","err","eof","out","threads","_","args","argc","?"],A=0,we=1,ve=2,ye=3,te=4,xe=5,ne=6,ae=7;var ke=10,qe=11,ze=12,Se=13,ie=1/0;function P(n){if(n===0)return"0";if(Number.isNaN(n))return"NaN";if(n===1/0)return"inf";if(n===-1/0)return"-inf";let e=String(n);if(!e.includes("e"))return e;let t=e.match(/^(-?)(\d)(?:\.(\d+))?e([+-]\d+)$/),a=t[1],i=t[2]+(t[3]||""),r=+t[4];return r>=0?a+(r>=i.length-1?i+"0".repeat(r-(i.length-1)):i.slice(0,r+1)+"."+i.slice(r+1)):a+"0."+"0".repeat(-r-1)+i}function J(n){if(!/^[+-]?((\d+\.?\d*|\.\d+)([eE][+-]?\d+)?|inf|infinity|nan)$/i.test(n))return null;let e=n.toLowerCase().replace(/^\+/,"");return e==="inf"||e==="infinity"?1/0:e==="-inf"||e==="-infinity"?-1/0:e==="nan"||e==="-nan"?NaN:Number(n)}function $e(n){let e=J(n.trim());return e===null?0:e}function U(n){let e=J(n);return e===null?null:P(e)===n?e:null}var g=n=>{let e=U(n);return e===null?n:e},b=n=>typeof n=="number"?P(n):typeof n=="string"?n:n.w,v=n=>typeof n=="number"?n:$e(b(n));function N(n,e){return typeof n=="number"&&typeof e=="number"&&!Number.isNaN(n)&&!Number.isNaN(e)?n===e:b(n)===b(e)}var F=n=>n===" "||n===`
`||n==="	"||n==="\r",Ee=n=>/[ \n\t\r]/.test(n);function le(n){let e=Array.from(n);return e.length>1&&(e[0]==="\\"||ge.includes(e[e.length-1]))}var oe=new Set(["check","guard","match","proxy"]),fe=["check","guard","match","proxy",">",">_","<","<_","w","+w","mv","r","r@","?)","&&&","***","n","+","-","*","/","^","%","!!","=","!=",";","&","==","<<",">>","<<=",">>=","l","-l","[l]","l=","l-","lcopy","byte_walk","byte_find_rows","byte_xfind_rows","byte_find_many_rows","byte_xfind_many_rows","#l","/l","l/","#s","f","+f","@f","f-","f_","_f","?eof","t","-t","<t",">t","t_read","sys_unix","sys_unix_ms","sys_mono_ms","sys_pid","#prng","`prng","><","//","<-","<--","(",")","~","##","tcp","#px","px*","px","px[]","@px","px=",">px","px>","@@","@=","json_quote","json_get","json_text","json_type","json_keys","json_set","byte_square","byte_hist","byte_len","byte_uint","byte_crc","byte_crc_extend","byte_cmp","byte_common","byte_power","byte_view","byte_xfind","byte_find","byte_le","byte_pad","byte_slice","byte_read","byte_publish","byte_append","byte_batch","byte_patch","to_hex","from_hex","tcp_listen","tcp_connect","tcp_accept","tcp_send","tcp_recv","tcp_close","udp_bind","udp_send","udp_recv","udp_close","db_open","db_get","db_put","db_del","db_keys","db_begin","db_commit","db_rollback","db_close"],Ae=new Set(fe),L=n=>Ae.has(n)?n:null,ce=fe,G=class{constructor(){this.map=new Map,this.names=[],this.local=[];for(let e of de)this.sym(e)}sym(e){let t=this.map.get(e);return t!==void 0||(t=this.names.length,this.names.push(e),this.local.push(e.length>1&&e[0]===":"),this.map.set(e,t)),t}name(e){return this.names[e]}};function R(n,e){let t=L(n);if(t)return[oe.has(t)?"native":"cmd",t];let a=Array.from(n);if(a.length>1&&a[0]==="\\"){let s=a.slice(1).join(""),l=L(s);if(l)return["native",l];let o=R(s,e);return o[0]==="word"?["push",g(o[1])]:o}let i=a[a.length-1],r=a.slice(0,-1).join("");if(r)switch(i){case"?":return["cond",!0,R(r,e)];case"!":return["cond",!1,R(r,e)];case"~":return["lookup",e.sym(r)];case"@":return["pop",e.sym(r)];case"$":return["def",e.sym(r)];case"`":return["setmem",e.sym(r)];case"#":return["setnum",e.sym(r)];case";":return["inc",e.sym(r)];case":":return["dec",e.sym(r)];case".":{let s=Array.from(r);return s.length>1&&s[s.length-1]==="."?["callpass",e.sym(s.slice(0,-1).join(""))]:["call",e.sym(r)]}}return["word",n,e.sym(n),U(n)]}function he(n,e,t){if(!e)return["word",n,t.sym(n),null];if(e==="..")return["callpass",t.sym(n)];let a=Array.from(e),i=a[a.length-1],r=a.slice(0,-1).join("");if(i==="?"||i==="!")return["cond",i==="?",he(n,r,t)];if(r)throw new Error(`\u27E8${n}\u27E9${e}: unknown suffix`);let s={"~":"lookup","@":"pop",$:"def","`":"setmem","#":"setnum",";":"inc",":":"dec",".":"call"}[i];if(!s)throw new Error(`\u27E8${n}\u27E9${e}: unknown suffix`);return[s,t.sym(n)]}function je(n,e,t){let a=n.length,i=1,r=e+1,s="",l=[];for(;r<a;){let o=n[r];if(o==="{")i++,s+=o,r++;else if(o==="}"){if(i--,i===0)return s&&l.push(["T",s]),[l,r+1];s+=o,r++}else if(o==="~"&&i===1){let _=r+1;for(;_<a&&n[_]!=="~"&&n[_]!=="{"&&n[_]!=="}"&&!F(n[_]);)_++;_<a&&n[_]==="~"?(_===r+1?s+="~":(s&&(l.push(["T",s]),s=""),l.push(["V",t.sym(n.slice(r+1,_).join(""))])),r=_+1):(s+="~",r++)}else s+=o,r++}throw new Error("unclosed {")}function Re(n,e){let t=[];for(let a of[["T",n],...e]){if(a[0]==="T"&&!a[1])continue;let i=t[t.length-1];a[0]==="T"&&i&&i[0]==="T"?i[1]+=a[1]:t.push([...a])}return t.every(a=>a[0]==="T")?["push",g(t.length?t[t.length-1][1]:"")]:["interp",t]}function se(n,e){let t=Array.from(n),a=t.length,i=[],r=[],s=new Map,l=0;for(;l<a;){if(F(t[l])){l++;continue}let o=l;if(t[l]==="\u27E8"){let c=l+1;for(;c<a&&t[c]!=="\u27E9";)c++;if(c>=a)throw new Error("unclosed \u27E8");let h=t.slice(l+1,c).join(""),p=c+1;for(;p<a&&!F(t[p]);)p++;let x=t.slice(c+1,p).join("");if(x==="private"){if(i.length||s.size||!h.trim())throw new Error("private needs one nonempty declaration at the start of a body");for(let u of h.trim().split(/\s+/u)){if(de.includes(u)||le(u)||u.length>1&&u.startsWith(":")||U(u)!==null||L(u)||/[{}⟨⟩~]/u.test(u))throw new Error("invalid private name: "+u);let z=e.sym(u);if(s.has(z))throw new Error("duplicate private name: "+u);s.set(z,e.sym(":"+u))}l=p;continue}i.push(he(h,x,e)),r.push(o),l=p;continue}let _="",d=!1,f=o;for(;l<a&&!F(t[l]);){let c=t[l];if(C[c]){_&&(i.push(R(_,e)),r.push(f),_="");let h="";if(C[c]==="fork"){let p=/^([A-Za-z_][\w-]*):(?=[^\s⟪¦⟫⨝])/.exec(t.slice(l+1,l+40).join(""));p&&(h=p[1],l+=Array.from(p[0]).length)}i.push(["mark",C[c],h]),r.push(l),l++,f=l;continue}if(c==="{"){let[h,p]=je(t,l,e);i.push(Re(_,h)),_="",r.push(f),l=p,d=!0;break}else if(c==="'"){let h=l+1;for(;h<a&&t[h]!=="'";)h++;if(h>=a)throw new Error("unclosed '");i.push(["push",g(_+t.slice(l+1,h).join(""))]),_="",r.push(f),l=h+1,d=!0;break}else _+=c,l++}if(!d&&_){let c=H[_]?[H[_],""]:/^\[\[([A-Za-z_][\w-]*):$/.test(_)?["fork",_.slice(2,-1)]:null;i.push(c?["mark",c[0],c[1]]:R(_,e)),r.push(f)}}if(s.size){if(!i.length||i.some(_=>_[0]==="mark"))throw new Error("private requires a plain script body");let o=new Set(["lookup","pop","def","setmem","setnum","inc","dec","call","callpass"]);for(let _ of i){for(;_[0]==="cond";)_=_[2];if(o.has(_[0])&&s.has(_[1])&&(_[1]=s.get(_[1])),_[0]==="interp")for(let d of _[1])d[0]==="V"&&s.has(d[1])&&(d[1]=s.get(d[1]))}}return Ne({ops:i,spans:r,src:n,unit:-1},t,e)}function Ne(n,e,t){if(!n.ops.some(d=>d[0]==="mark"))return n;let a=[],i=0;for(let d=0;d<=e.length;d++)a.push(i),e[d]===`
`&&i++;let r=n.ops.map((d,f)=>d[0]==="mark"?{m:d[1],label:d[2],at:n.spans[f],line:a[n.spans[f]]}:{v:d,at:n.spans[f],line:a[n.spans[f]]}),s;try{s=ee(r)}catch(d){throw d instanceof k?new Error(`at ${d.at}: ${d.message}`):d}let l=d=>{let f=[],c=[];for(let h of d)h.region?(f.push(o(h)),c.push(h.at)):(f.push(h.v),c.push(h.at));return{ops:f,spans:c,src:n.src,unit:n.unit}},o=d=>{let f=d.region.filter(p=>p.fork);if(f.length===1&&f[0].fork.length===1&&f[0].fork[0].length===1&&f[0].fork[0][0].v){let p=f[0].fork[0][0].v,x=p[0]==="word"&&p[1].endsWith("\u2026")&&p[1].length>1?p[1].slice(0,-1):p[0]==="callpass"&&t.name(p[1]).endsWith(".")?t.name(p[1]).slice(0,-1):null;if(x)return["lanes",{spread:t.sym(x),shared:l(d.region.filter(u=>!u.fork)),lanes:[],at:d.at}]}let c;try{c=K(d.region)}catch(p){throw p instanceof k?new Error(`at ${p.at}: ${p.message}`):p}let h=f.every(p=>p.fork.every(x=>x.every(u=>u.v&&u.v[0]==="push")));return["lanes",{lanes:c.map(l),simd:h,at:d.at}]},_=l(s);return _.unit=n.unit,_}var E=(1n<<64n)-1n,V=(n,e)=>(n<<BigInt(e)|n>>BigInt(64-e))&E;function O(n){n.z=n.z+0x9E3779B97F4A7C15n&E;let e=n.z;return e=(e^e>>30n)*0xBF58476D1CE4E5B9n&E,e=(e^e>>27n)*0x94D049BB133111EBn&E,e^e>>31n}var M=class{constructor(e,t){let a={z:(e^V(t,32))&E};this.s=[O(a),O(a),O(a),O(a)]}next(){let e=this.s,t=V(e[1]*5n&E,7)*9n&E,a=e[1]<<17n&E;return e[2]^=e[0],e[3]^=e[1],e[1]^=e[2],e[0]^=e[3],e[2]^=a,e[3]=V(e[3],45),t}f64(){return Number(this.next()>>11n)/2**53}},Y=n=>BigInt.asUintN(64,BigInt(Math.trunc(n))),X=()=>BigInt(Math.floor(Math.random()*2**32))<<32n|BigInt(Math.floor(Math.random()*2**32)),T=class extends Error{};function q(n){return n>=1?n>=256?255:Math.floor(n)-1:0}function I(n,e){if(!(n>=0))return-1;let t=Math.floor(n);return t<e?t:-1}function Te(n,e,t,a,i,r){let s=I(e,n.w),l=I(t,n.h);if(s>=0&&l>=0){let o=(l*n.w+s)*3;n.px[o]=q(a),n.px[o+1]=q(i),n.px[o+2]=q(r)}}var W=class extends Error{constructor(e){super("exit "+e),this.code=e}};var D=class{constructor(e={}){this.it=new G,this.args=[],this.ow=!1,this.mem=[],this.nums=[],this.scripts=[],this.lists=[],this.repl=new Map,this.replNum=!1,this.gen=1,this.bound=ie,this.frames=[],this.units=new Map,this.unitIds=new Map,this.rng=null,this.fs=[],this.touched=[],this.lmap=new Map,this.site=[-1,0],this.ops=0,this.lib=e.lib||{},this.vfs=e.vfs||new Map,this.canvas=null,this.pictures=[],this.write=e.write||(t=>{typeof process<"u"&&process.stdout.write(t)}),this.handles=new Map,this.hostWord=null,this.stdin=e.stdin||null,this.shell=e.shell||null,this.natives=new Map,this.reads=null,this.writes=null,this.tracking=!1,this.lastInterp=null,this.laneAt=null,this.laneStack=[],this.lanesJoined=null,this.laneView=null,this.onJoin=null,this.B={n:1/0},Be(this)}setArgv(e){this.lists[qe]=e.map(g),this.nset(ze,e.length)}native(e,t){this.natives.set(e,t);let a={val:e,code:{n:t},gen:0,nat:e};this.repl.has(e)||this.repl.set(e,[]),this.repl.get(e).unshift(a)}fail(e){throw new T(this.laneAt!==null?`lane ${this.laneAt}: ${e}`:e)}pop(e){return this.args.length||this.fail(`${e}: stack is empty`),this.args.pop()}name(e){let t=this.it.name(e),a=t.indexOf("");return a<0?t:t.slice(0,a)}l(e){return this.it.local[e]?this.localSym(e):e}localSym(e){let t=Math.max(0,this.fs.length-1),a=e+","+t,i=this.lmap.get(a);return i===void 0&&(i=this.it.sym(this.it.name(e)+""+t),this.it.local[i]=!1,this.lmap.set(a,i)),this.touch(t,i),i}touch(e,t){for(;this.touched.length<=e;)this.touched.push([]);this.touched[e].includes(t)||this.touched[e].push(t)}clearLocals(e){if(e<this.touched.length&&this.touched[e].length){for(let t of this.touched[e])this.mem[t]=void 0,this.nums[t]=void 0,this.lists[t]=void 0,this.scripts[t]=void 0;this.touched[e]=[]}}visible(e){let t=this.repl.get(e);if(!t)return null;for(let a=t.length-1;a>=0;a--)if(t[a].gen<this.bound)return t[a];return null}tryExpand(e){let t=this.visible(e);if(!t)return!1;if(!t.code)this.args.push(t.val);else if(t.code.n){let a=this.bound;this.bound=t.gen,t.code.n(this),this.bound=a}else this.fs.push({body:{ops:t.code.u},pc:0,bound:t.gen,lib:t.lib});return!0}wordRc(e,t,a){if(a!==null){if(this.replNum&&this.tryExpand(e))return;this.args.push(a);return}this.preWord&&this.preWord(e)||this.repl.size&&this.tryExpand(e)||this.hostWord&&this.hostWord(this,e)||this.args.push({w:e,k:t})}cmdSite(e){return!oe.has(e)&&this.repl.size&&this.tryExpand(e)?!1:this.cmd(e)}popTo(e){e=this.l(e),this.args.length||this.fail(`${this.name(e)}@: stack is empty`),this.mset(e,this.args.pop())}cv(){return this.canvas||(this.canvas={w:256,h:256,px:new Uint8Array(256*256*3)}),this.canvas}need(e,t){this.args.length<e&&this.fail(`${t}: needs ${e} args, stack has ${this.args.length}`)}t(e){return b(this.args[e])}optT(e){return e<this.args.length?b(this.args[e]):null}x(e){return v(this.args[e])}argSym(e){let t=this.args[e],a=typeof t=="object"?t.k:this.it.sym(b(t));return this.l(a)}dest(e,t){return this.args.length>e?this.argSym(e):t}nset(e,t){this.nums[e]=t,this.writes&&this.writes.add(e)}mset(e,t){this.mem[e]=t,this.writes&&this.writes.add(e)}wrote(e){this.writes&&this.writes.add(e)}read(e){this.reads&&this.reads.add(e)}getVal(e){return this.reads&&this.reads.add(e),this.mem[e]!==void 0?this.mem[e]:this.nums[e]!==void 0?this.nums[e]:e===Se?String(X()):"404"}interp(e){return b(this.getVal(this.l(e)))}lookup(e){return e=this.l(e),!this.replNum&&this.mem[e]===void 0&&this.nums[e]!==void 0?(this.read(e),this.args.push(this.nums[e]),!1):this.dispatch(this.getVal(e))}dispatch(e){let t=null;if(typeof e=="number"){if(this.replNum&&this.tryExpand(P(e)))return!1}else if(typeof e=="object"){if(this.repl.size&&this.tryExpand(e.w)||this.hostWord&&this.hostWord(this,e.w,!0))return!1}else t=e;if(t!==null&&t&&!Ee(t)){let a=L(t);if(a)return this.cmdSite(a);if(le(t)||t[0]==="\u27E8"){let i;if(t[0]==="\u27E8"){let s;try{s=se(t,this.it)}catch{s=null}if(!s||s.ops.length!==1)return this.args.push(e),!1;i=s.ops[0]}else i=R(t,this.it);return this.step(i,!1)==="done"}if(this.repl.size&&this.tryExpand(t)||this.hostWord&&this.hostWord(this,t,!0))return!1}return this.args.push(e),!1}joined(){return this.args.map(b).join(" ")}setMem(e){e=this.l(e);let t=this.args.length===1?this.args.pop():g(this.joined());this.args=[],this.mset(e,t)}setNum(e){e=this.l(e);let t=this.args.length?v(this.args[0]):0;this.args=[],this.nset(e,t)}incBy(e,t){e=this.l(e);let a=1;this.args.length&&(a=v(this.args[0]),this.args=[]);let i=this.nums[e]??0;this.nset(e,i+t*a)}codeOf(e){let t=this.units.get(e);return t||(t=this.reader?this.reader(e):se(e,this.it),t.unit=this.unitIds.has(e)?this.unitIds.get(e):-1,this.units.size>4096&&this.units.clear(),this.units.set(e,t),t)}defScript(e){e=this.l(e);let t=this.joined().replace(/\|/g,"~");this.args=[];let a;try{a=this.codeOf(t)}catch(i){this.fail(`${this.name(e)}$: ${i.message}`)}this.scripts[e]={u:a,b:this.gen}}libTexts(){return this._libTexts||(this._libTexts=new Set(Object.values(this.lib)))}inLib(){let e=this.fs[this.fs.length-1];return!!(e&&e.lib)}libSrc(e){let t=e.replace(/^\.\//,"");return this.lib[t]??null}fileText(e){let t=e.replace(/^\.\//,"");return this.vfs.has(t)?this.vfs.get(t):this.libSrc(t)}frameFor(e){let t=this.scripts[e];if(t)return t.n?(t.n(this),null):{body:{ops:t.u},pc:0,bound:t.b};let a=this.name(e);if(this.fileFrame&&this.fileText(a)!==null)return this.fileFrame(a);this.fail(`${a}.: no script or file named '${a}'`)}call(e){let t=this.frameFor(e);t&&this.fs.push(t)}count(e,t){let a=this.args[e],i=typeof a=="number"?a:J(b(a).trim())??NaN;if(Number.isFinite(i)&&i>=0&&Number.isInteger(i))return i;this.fail(`${t}: repeat count must be a whole number >= 0, got '${b(a)}'`)}repeat(e){let t=this.count(0,this.name(e)+".");this.fs.push({body:{rep:{k:e,i:0,n:t,amp:!1}},pc:0,bound:this.bound})}callSite(e){e=this.l(e),this.args.length===1?this.repeat(e):this.call(e)}srcFrame(e){let t;try{t=this.codeOf(e)}catch(a){this.fail("parse: "+a.message)}return{body:{ops:t},pc:0,bound:ie}}runSrc(e){this.fs.push(this.srcFrame(e))}fileFrame(e){let t=this.fileText(e);t===null&&this.fail(`${e}: No such file or directory (os error 2)`);let a=this.srcFrame(t);return this.libTexts().has(t)&&(a.lib=!0),a}hostFrame(e){return{body:{host:e},pc:0,bound:this.bound}}guarded(e){try{return e(this),null}catch(t){return this.statusOf(t)}}statusOf(e){let t;if(e instanceof T)t={error:e.message};else if(e instanceof W)t={exit:e.code};else if(e instanceof RangeError)t={error:"too deep: "+e.message};else throw e;for(this.resetFrames(),this.laneView&&this.endView();this.laneStack.length;)this.useState(this.laneStack.pop().fork);return this.laneAt=null,t}resetFrames(){for(;this.fs.length;)this.fs.pop(),this.clearLocals(this.fs.length)}runText(e,t=1/0){let a=this.guarded(i=>i.runSrc(e));return a||this.run(t)}run(e=1/0){e>Number.MAX_SAFE_INTEGER&&(e=Number.MAX_SAFE_INTEGER);let t={n:e},a=this.B;this.B=t;try{let i=this.runTo(0);return this.ops+=e-t.n,i}catch(i){return this.ops+=e-t.n,this.statusOf(i)}finally{this.B=a}}runTo(e){for(;;)try{return this.runInner(this.B,e)}catch(t){if(!(t instanceof T)||!this.recover||!this.recover(t,e))throw t}}recover(e,t){let a=this.fs.length-1;for(;a>=t&&!this.fs[a].catch;)a--;if(a<t)return!1;let i=this.fs[a].catch;for(;this.fs.length>a;)this.fs.pop(),this.clearLocals(this.fs.length);for(this.frames.length=Math.min(this.frames.length,i.frames);this.laneStack.length>i.lanes;)this.useState(this.laneStack.pop().fork);return this.laneAt=i.laneAt,this.args=[],this.mset(ne,g(e.message)),this.runSrc(i.h),!0}st(e){this.fs.length>e+1&&this.runTo(e+1),this.bound=this.fs[e].bound}endFrame(e){this.clearLocals(e),this.fs.splice(e,1),e<this.touched.length&&this.touched.splice(e,1)}tailInto(e,t){let a=this.touched[e]&&this.touched[e].includes(t);a||this.clearLocals(e);let i=this.frameFor(t);if(a&&this.clearLocals(e),i)if(this.fs.length>e+1){let r=this.fs.splice(e+1);this.fs[e]=i,this.fs.push(...r)}else this.fs[e]=i;else this.endFrame(e)}canFastTail(e){return this.fs.length===e+1&&!(this.touched[e]&&this.touched[e].length)}runInner(e,t=0){for(;;){let a=this.fs.length;if(a<=t)return"done";if(e.n<=0)return"ran";let i=a-1,r=this.fs[i];this.bound=r.bound;let s=r.body;if(s.ops&&s.ops.fn){e.n--;let l=s.ops.fn(this,i);l&&l.tail!==void 0?this.tailInto(i,l.tail):this.endFrame(i)}else if(s.ops){if(this.interpret(e,i,r))return"ran"}else s.rep?(e.n--,this.repStep(i,s.rep)):s.host&&(e.n--,this.endFrame(i),s.host(this))}}interpret(e,t,a){let i=a.body.ops,r=i.ops.length,s=a.pc;for(;;){let l="end",o=0;for(;s<r;){if(e.n<=0)return this.fs[t].pc=s,!0;e.n--,this.site=[i.unit,s],this.siteCode=i;let _=i.ops[s];s++;let d=this.step(_,s===r);if(d==="done"){this.fs.length=t+1,l="end";break}if(d&&d.tail!==void 0){l="tail",o=d.tail;break}if(this.fs.length!==t+1){l="pushed";break}}if(l==="end")this.endFrame(t);else if(l==="pushed")s===r?this.endFrame(t):this.fs[t].pc=s;else{if(this.canFastTail(t)){let _=this.scripts[o];if(_&&_.u){this.fs[t].body={ops:_.u},this.fs[t].bound=_.b,this.fs[t].pc=0,this.bound=_.b,i=_.u,r=i.ops.length,s=0;continue}}this.tailInto(t,o)}return!1}}repStep(e,t){if(t.i<t.n){let a=t.i;t.i++,t.amp&&this.nset(we,a),this.args=[],this.call(t.k)}else this.args=[],this.endFrame(e)}step(e,t){switch(e[0]){case"push":this.args.push(e[1]);break;case"interp":this.interpOp(e[1]);break;case"lanes":this.lanesOp(e[1]);break;case"word":this.wordRc(e[1],e[2],e[3]);break;case"cmd":if(this.cmdSite(e[1]))return"done";break;case"native":if(this.cmd(e[1]))return"done";break;case"pop":this.popTo(e[1]);break;case"lookup":if(this.lookup(e[1]))return"done";break;case"def":this.defScript(e[1]);break;case"setmem":this.setMem(e[1]);break;case"setnum":this.setNum(e[1]);break;case"inc":this.incBy(e[1],1);break;case"dec":this.incBy(e[1],-1);break;case"call":{let a=this.l(e[1]);if(t)return this.args.length===1?(this.repeat(a),null):{tail:a};this.args.length===1?this.repeat(a):this.call(a);break}case"callpass":{let a=this.l(e[1]);if(t)return{tail:a};this.call(a);break}case"cond":if(this.ow===e[1])return this.step(e[2],t);break}return null}interpOp(e){let t=this.reads,a=this.tracking?new Set:null;a&&(this.reads=a);let i="";for(let s of e)i+=s[0]==="T"?s[1]:this.interp(s[1]);this.reads=t;let r=g(i);if(this.args.push(r),a){if(t)for(let s of a)t.add(s);this.lastInterp={v:r,parts:e,reads:a,at:this.args.length}}}state(){return{mem:this.mem,nums:this.nums,lists:this.lists,scripts:this.scripts,repl:this.repl}}useState(e){this.mem=e.mem,this.nums=e.nums,this.lists=e.lists,this.scripts=e.scripts,this.repl=e.repl}copyState(e){return{mem:e.mem.slice(),nums:e.nums.slice(),lists:e.lists.map(t=>t&&t.slice()),scripts:e.scripts.slice(),repl:new Map([...e.repl].map(([t,a])=>[t,a.slice()]))}}laneWrites(e,t){let a=new Set,i=new Set,r=Math.max(e.mem.length,e.nums.length,e.lists.length,e.scripts.length);for(let s=0;s<r;s++){let l=e.lists[s],o=t.lists[s],_=l!==o&&(!l||!o||l.length!==o.length||l.some((d,f)=>d!==o[f]));(e.mem[s]!==t.mem[s]||e.nums[s]!==t.nums[s]||e.scripts[s]!==t.scripts[s]||_)&&a.add(s)}for(let[s,l]of e.repl){let o=t.repl.get(s);(!o||o.length!==l.length||l.some((_,d)=>_!==o[d]))&&i.add(s)}return{names:a,repl:i}}lanesOp(e){let t=this.args,a={L:e,fork:this.state(),lanes:[],laneAt:this.laneAt,view:this.laneView,ow0:this.ow};this.endView(),this.laneStack.push(a);let i=e.spread!=null?(this.lists[this.l(e.spread)]||[]).slice():null,r=i?i.length:e.lanes.length,s=this.bound,l=-1,o=()=>{if(l>=0){let _=this.state();a.lanes[l]={args:this.args,st:_,w:this.laneWrites(_,a.fork)},this.useState(a.fork)}if(l++,l>=r){this.joinLanes(a,t);return}this.fs.push(this.hostFrame(o)),this.args=i?[...t,i[l]]:t.slice(),this.useState(this.copyState(a.fork)),this.laneAt=l,this.ow=a.ow0,this.fs.push({body:{ops:i?e.shared:e.lanes[l]},pc:0,bound:s})};this.fs.push(this.hostFrame(o)),this.args=[]}joinLanes(e,t){this.useState(e.fork),this.ow=e.ow0,this.laneStack.pop(),this.laneAt=e.laneAt,this.args=t,this.lanesJoined=e,this.onJoin&&this.onJoin(e)}joinedLanes(e){return this.lanesJoined||this.fail(`${e}: no joined lanes`),this.lanesJoined.lanes}viewLane(e){this.endView();let t=this.joinedLanes("lane")[e];t||this.fail(`lane: no lane ${e}, there are ${this.lanesJoined.lanes.length}`);let a=[];for(let r of t.w.names)a.push([r,this.mem[r],this.nums[r],this.lists[r],this.scripts[r]]),this.mem[r]=t.st.mem[r],this.nums[r]=t.st.nums[r],this.lists[r]=t.st.lists[r],this.scripts[r]=t.st.scripts[r];let i=[];for(let r of t.w.repl)i.push([r,this.repl.get(r)]),this.repl.set(r,t.st.repl.get(r));this.laneView={lane:t,saved:a,savedR:i}}endView(){let e=this.laneView;if(!e)return;let t=e.lane.st;for(let[a,i,r,s,l]of e.saved)this.mem[a]===t.mem[a]&&(this.mem[a]=i),this.nums[a]===t.nums[a]&&(this.nums[a]=r),this.lists[a]===t.lists[a]&&(this.lists[a]=s),this.scripts[a]===t.scripts[a]&&(this.scripts[a]=l);for(let[a,i]of e.savedR)this.repl.get(a)===t.repl.get(a)&&(i?this.repl.set(a,i):this.repl.delete(a));this.laneView=null}onErr(e,t){if(this.args.length>e){let a=this.t(e);this.args=[],this.mset(ne,g(t)),this.runSrc(a)}else this.fail(t)}list(e){return this.lists[e]||(this.lists[e]=[]),this.lists[e]}seedOf(){return this.args.length?this.args.length===1?[Y(this.x(0)),0n]:[Y(this.x(0)),Y(this.x(1))]:null}handle(e){let t=this.handles.get(e);if(!t)throw new Error("no open file");return t}cmd(e){let t=Oe[e];t||this.fail(`${e}: not part of this page`);let a=t.call(this,e);return a!==void 0?a:(this.args=[],!1)}};function j(n){this.need(2,n);let e=this.x(0),t=this.x(1),a=n==="+"?e+t:n==="-"?e-t:n==="*"?e*t:n==="/"?e/t:n==="^"?Math.pow(e,t):e%t;n==="%"&&a<0&&(a+=Math.abs(t)),this.nset(this.dest(2,A),a)}function S(n){this.need(2,n);let e=this.args[0],t=this.args[1];this.ow=pe(n,e,t,this.ow)}function pe(n,e,t,a){return n==="="?N(e,t):n==="!="?!N(e,t):n===";"?a&&!N(e,t):n==="&"?a&&N(e,t):n==="=="?v(e)===v(t):n==="<<"?v(e)<v(t):n===">>"?v(e)>v(t):n==="<<="?v(e)<=v(t):v(e)>=v(t)}function w(n){this.fail(`${n}: threads and the network are not part of the browser machine`)}function re(n){let e=n.seedOf();return e?n.rng=new M(e[0],e[1]):n.rng||(n.rng=new M(X(),X())),n.rng}function Z(n){if(/[\uD800-\uDFFF]/u.test(n))throw new Error("invalid JSON");return JSON.stringify(n).replace(/\\(?:\\|b|f)/g,e=>e==="\\b"?"\\u0008":e==="\\f"?"\\u000c":e)}function be(n){return Object.keys(n).sort((e,t)=>{let a=Array.from(e),i=Array.from(t);for(let r=0;r<Math.min(a.length,i.length);r++){let s=a[r].codePointAt(0)-i[r].codePointAt(0);if(s)return s}return a.length-i.length})}function $(n,e=0){if(e>200)throw new Error("invalid JSON");if(n===null||typeof n=="boolean")return String(n);if(typeof n=="string")return Z(n);if(typeof n=="number"){if(!Number.isFinite(n))throw new Error("invalid JSON");return P(n)}return Array.isArray(n)?"["+n.map(t=>$(t,e+1)).join(",")+"]":"{"+be(n).map(t=>Z(t)+":"+$(n[t],e+1)).join(",")+"}"}function _e(n){let e;try{e=JSON.parse(n)}catch{throw new Error("invalid JSON")}return $(e),e}function ue(n,e,t,a){let i=_=>{if(_.length>33554432||_.length%2||/[^0-9a-f]/i.test(_))throw new Error("invalid hex");return _.toLowerCase()},r=_=>{if(!/^\+?[0-9]+$/.test(_)||Number(_)>16777216)throw new Error("invalid byte count");return Number(_)};if(n==="byte_le"){if(!/^\+?[0-9]+$/.test(e)||Number(e)>4294967295)throw new Error("invalid unsigned integer");let _=r(t);if(_<1||_>4||Number(e)>=256**_)throw new Error("integer does not fit");return Number(e).toString(16).padStart(_*2,"0").match(/../g).reverse().join("")}let s=i(e);if(n==="byte_square"||n==="byte_power"){let _=n==="byte_square"?2:r(t);if(_<1||_>8)throw new Error("invalid byte power");if(s.length*_>33554432)throw new Error(_===2?"square output too large":"power output too large");let d=Array.from({length:256},(f,c)=>(BigInt(c)**BigInt(_)).toString(16).padStart(2*_,"0").match(/../g).reverse().join(""));return s.replace(/../g,f=>d[parseInt(f,16)])}if(n==="byte_view"){let _=r(t);if(_>511)throw new Error("invalid byte transform");let d=new Uint8Array(s.length/2);for(let f=0;f<d.length;f++)d[_<256?f:d.length-1-f]=parseInt(s.slice(2*f,2*f+2),16)^_;return Array.from(d,f=>f.toString(16).padStart(2,"0")).join("")}if(n==="byte_hist"){let _=new Uint32Array(256),d=[];for(let f=0;f<s.length;f+=2)_[parseInt(s.slice(f,f+2),16)]++;return _.forEach((f,c)=>{f&&d.push(c,f)}),d.join(" ")}if(n==="byte_len")return String(s.length/2);if(n==="byte_uint"){if(!s||s.length>8)throw new Error("expected one to four bytes");return String(parseInt(s.match(/../g).reverse().join(""),16))}if(n==="byte_slice"){let _=r(t)*2,d=_+r(a)*2;if(d>s.length)throw new Error("slice out of bounds");return s.slice(_,d)}if(n==="byte_pad"){let _=r(t)*2;if(_<s.length)throw new Error("padding would truncate");return s.padEnd(_,"0")}if(n==="byte_crc"||n==="byte_crc_extend"){if(n==="byte_crc_extend"&&(!/^\+?[0-9]+$/.test(t)||Number(t)>4294967295))throw new Error("invalid CRC-32");let _=n==="byte_crc"?-1:~Number(t);for(let d=0;d<s.length;d+=2){_^=parseInt(s.slice(d,d+2),16);for(let f=0;f<8;f++)_=_>>>1^(_&1?3988292384:0)}return String(~_>>>0)}let l=i(t);if(n==="byte_xfind"){if(l.length>s.length)return"-1";if(l.length<=2)return"0";let _=(c,h)=>parseInt(c.slice(2*h,2*h+2),16),d=new Uint8Array(l.length/2-1),f=new Uint32Array(d.length);for(let c=0;c<d.length;c++)d[c]=_(l,c)^_(l,c+1);for(let c=1,h=0;c<d.length;c++){for(;h&&d[h]!==d[c];)h=f[h-1];d[h]===d[c]&&h++,f[c]=h}for(let c=1,h=0,p=_(s,0);c<s.length/2;c++){let x=_(s,c),u=p^x;for(p=x;h&&d[h]!==u;)h=f[h-1];if(d[h]===u&&h++,h===d.length)return String(c-h)}return"-1"}if(n==="byte_find"){let _=s.indexOf(l);for(;_>=0&&_%2;)_=s.indexOf(l,_+1);return String(_<0?-1:_/2)}if(n==="byte_cmp")return String(s===l?0:s<l?-1:1);let o=0;for(;o<s.length&&s[o]===l[o];)o++;return String(Math.floor(o/2))}function Ce(n,e,t,a){if(n.startsWith("byte_"))return ue(n,e,t,a);if(n==="to_hex")return Array.from(new TextEncoder().encode(e),_=>_.toString(16).padStart(2,"0")).join("");if(n==="from_hex"){if(e.length%2||/[^0-9a-f]/i.test(e))throw new Error("invalid hex");let _=Uint8Array.from(e.match(/../g)||[],d=>parseInt(d,16));try{return new TextDecoder("utf-8",{fatal:!0,ignoreBOM:!0}).decode(_)}catch{throw new Error("invalid UTF-8")}}if(n==="json_quote")return Z(e);let i=_e(e);if(t&&!t.startsWith("/")||/~(?![01])/.test(t))throw new Error("invalid pointer");let r=t.split("/").slice(1).map(_=>_.replace(/~1/g,"/").replace(/~0/g,"~")),s=n==="json_set",l=s&&_e(a);if(s&&!r.length)return $(l);let o=i;for(let _=0;_<r.length;_++){let d=r[_],f=s&&_===r.length-1;if(o===null||typeof o!="object")throw new Error("missing");if(Array.isArray(o)){if(f&&d==="-")return o.push(l),$(i);if(!/^(0|[1-9][0-9]*)$/.test(d))throw new Error("invalid index");if(+d>=o.length)throw new Error("missing")}if(f)return Object.defineProperty(o,d,{value:l,enumerable:!0,writable:!0,configurable:!0}),$(i);if(!Object.prototype.hasOwnProperty.call(o,d))throw new Error("missing");o=o[d]}if(n==="json_type")return o===null?"null":Array.isArray(o)?"array":typeof o;if(n==="json_text"){if(typeof o!="string")throw new Error("expected string");return o}if(n==="json_keys"){if(o===null||typeof o!="object"||Array.isArray(o))throw new Error("expected object");return $(be(o))}return $(o)}function m(n){let e=["json_set","byte_slice"].includes(n)?3:["json_quote","to_hex","from_hex","byte_crc","byte_square","byte_hist","byte_len","byte_uint"].includes(n)?1:2;this.need(e+1,n),this.args.length!==e+1&&this.fail(n+": expected "+(e+1)+" args");let t=this.argSym(e),a;try{a=Ce(n,this.t(0),this.optT(1),this.optT(2)),this.ow=!0}catch(i){a=i.message,this.ow=!1}this.mset(t,g(a))}function y(n){this.fail(n+": disk stores need the native host")}function B(n){this.need(5,n);let e=this.argSym(0),t=this.argSym(4);this.read(e),this.ow=!1;let a=this.lists[e]||[],i=d=>/^\+?[0-9]+$/.test(d)?Number(d):NaN,r=i(this.t(1)),s=i(this.t(2));if(!(r<=s&&s<=a.length))return;let l;if(n.includes("_many_")){let d=this.argSym(3);this.read(d);let f=this.lists[d]||[];if(!f.length||f.length>64||(s-r)*f.length>1048576||(l=f.map(c=>b(c)),l.reduce((c,h)=>c+h.length,0)>131072))return}else l=[this.t(3)];if(l.some(d=>d.length>33554432||d.length%2||/[^0-9a-f]/i.test(d)))return;let o=[],_=n.startsWith("byte_x")?"byte_xfind":"byte_find";try{for(let d=r;d<s;d++)for(let f of l)o.push(Number(ue(_,b(a[d]),f)))}catch{return}this.wrote(t),this.lists[t]=o,this.ow=!0}var Oe={json_quote:m,json_get:m,json_text:m,json_type:m,json_keys:m,json_set:m,byte_hist:m,byte_len:m,byte_uint:m,byte_crc:m,byte_crc_extend:m,byte_cmp:m,byte_common:m,byte_power:m,byte_view:m,byte_xfind:m,byte_find:m,byte_le:m,byte_pad:m,byte_slice:m,byte_read:y,byte_publish:y,byte_append:y,byte_batch:y,byte_square:m,byte_patch:y,to_hex:m,from_hex:m,tcp_listen:w,tcp_connect:w,tcp_accept:w,tcp_send:w,tcp_recv:w,tcp_close:w,udp_bind:w,udp_send:w,udp_recv:w,udp_close:w,db_open:y,db_get:y,db_put:y,db_del:y,db_keys:y,db_begin:y,db_commit:y,db_rollback:y,db_close:y,">"(){this.write(`
`+this.args.map(n=>" "+b(n)).join(""))},">_"(){this.write(this.args.map(b).join(""))},"<"(n){this.need(1,n);let e=this.t(0);this.shell||this.fail("<: no shell in the browser");let t;try{t=this.shell(e)}catch(a){this.fail(`<: ${e}: ${a.message}`)}this.mset(ve,g(t.out)),this.nset(ye,t.code)},"<_"(){let n=this.dest(0,ke),e=this.stdin?this.stdin():null;this.mset(n,g(e===null?"":e)),this.mset(ae,e===null?1:0)},w(n){this.need(2,n),this.vfs.set(this.t(0),this.t(1))},"+w"(n){this.need(2,n),this.vfs.set(this.t(0),(this.vfs.get(this.t(0))||"")+this.t(1))},mv(n){this.need(2,n);let e=this.t(0),t=this.t(1);this.vfs.has(e)||this.fail(`mv: ${e} ${t}: No such file or directory (os error 2)`),this.vfs.set(t,this.vfs.get(e)),this.vfs.delete(e)},r(n){this.need(1,n);let e=this.t(0),t=this.args.length>1?this.argSym(1):this.argSym(0),a=this.fileText(e);a===null&&this.fail(`r: ${e}: No such file or directory (os error 2)`),this.mset(t,g(a))},"r@"(n){this.need(4,n);let e=this.t(0),t=this.x(1),a=this.x(2),i=this.argSym(3),r=this.fileText(e);r===null&&this.fail(`r@: ${e}: No such file or directory (os error 2)`);let s=new TextEncoder().encode(r).slice(t,t+a);this.mset(i,g(new TextDecoder().decode(s)))},check(n){this.need(3,n);let e=b(this.args.pop());["=","!=","==","<<",">>","<<=",">>="].includes(e)||this.fail("check: expected =, !=, ==, <<, >>, <<= or >>=");let t=this.args.pop(),a=this.args.pop();return this.args.push(Number(pe(e,a,t,!1))),!1},guard(n){this.need(3,n);let e=this.args.pop(),t=this.args.pop();return this.runSrc(b(v(this.args.pop())!==0?t:e)),!1},match(){let n=this.args.length;(n<4||n%2)&&this.fail("match: expected subject, key/body pairs and default");let e=1;for(;e<n-1&&!N(this.args[0],this.args[e]);)e+=2;let t=this.t(e===n-1?e:e+1);return this.args=[],this.runSrc(t),!1},proxy(){(this.args.length!==3||!this.t(2))&&this.fail("proxy: expected getter, setter and nonempty name");let n=["get","set"].map((e,t)=>{let a=this.t(2)+"."+e,i=this.l(this.it.sym(a));try{return[i,this.codeOf(this.t(t).replace(/\|/g,"~"))]}catch(r){this.fail(a+"$: "+r.message)}});for(let[e,t]of n)this.scripts[e]={u:t,b:this.gen}},"?)"(n){this.need(2,n);let e=this.t(0),t=this.t(1),a=this.optT(2);this.args=[];let i=e.split(/\s+/).filter(Boolean),r=null;for(let l=0;l+1<i.length;l+=2)if(i[l]===t){r=i[l+1];break}let s=r??a;return s!==null&&this.runSrc(s),!1},"&&&"(n){this.need(2,n);let e=this.count(0,"&&&"),t=this.argSym(1);this.fs.push({body:{rep:{k:t,i:0,n:e,amp:!0}},pc:0,bound:this.bound})},"***":w,t:w,"-t":w,"<t":w,">t":w,t_read:w,tcp:w,n(n){this.need(2,n);let e=this.x(0);this.nset(this.argSym(1),e)},"#px"(n){this.need(2,n);let e=s=>s>=1?s>65535?65535:Math.floor(s):1,t=e(this.x(0)),a=e(this.x(1)),i=this.cv();t*a>268435456&&this.fail(`#px: ${t} ${a} is more than 268435456 pixels`);let r=new Uint8Array(t*a*3);for(let s=0;s<Math.min(a,i.h);s++)r.set(i.px.subarray(s*i.w*3,s*i.w*3+Math.min(t,i.w)*3),s*t*3);i.w=t,i.h=a,i.px=r},"px*"(n){this.need(3,n);let e=this.cv(),t=[q(this.x(0)),q(this.x(1)),q(this.x(2))];for(let a=0;a<e.w*e.h;a++)e.px.set(t,a*3)},px(n){this.need(5,n),Te(this.cv(),this.x(0),this.x(1),this.x(2),this.x(3),this.x(4))},"px[]"(n){this.need(7,n);let e=this.cv(),t=[0,1,2,3,4,5,6].map(_=>this.x(_)),a=(_,d,f)=>{if(_!==_||d!==d)return[0,0];let c=Math.max(0,Math.floor(_)),h=Math.min(f,Math.floor(_)+Math.floor(d));return h>c?[c,h]:[0,0]},[i,r]=a(t[0],t[2],e.w),[s,l]=a(t[1],t[3],e.h),o=[q(t[4]),q(t[5]),q(t[6])];for(let _=s;_<l;_++)for(let d=i;d<r;d++)e.px.set(o,(_*e.w+d)*3)},"@px"(n){this.need(5,n);let e=this.cv(),t=I(this.x(0),e.w),a=I(this.x(1),e.h),i=t<0||a<0?[1,1,1]:[0,1,2].map(r=>e.px[(a*e.w+t)*3+r]+1);for(let r=0;r<3;r++)this.nset(this.argSym(2+r),i[r])},"px="(n){this.need(3,n);let e=this.cv(),t=e.w*e.h;for(let a=0;a<3;a++){let i=this.argSym(a);this.read(i);let r=this.lists[i]||[];for(let s=0;s<r.length&&s<t;s++)e.px[s*3+a]=q(v(r[s]))}},"@@"(n){this.need(1,n);let e=this.args.length,t=this.t(0),a=e>=3?[Math.max(0,Math.floor(this.x(1))),Math.max(0,Math.floor(this.x(2)))]:null,i=[];for(let r=a?a[0]:0;!a||r<a[0]+a[1];r++){let s=this.l(this.it.sym(t+r));if(!(this.mem[s]!==void 0||this.nums[s]!==void 0)&&!a)break;i.push(this.getVal(s))}return this.args=i,!1},"@="(n){this.need(1,n);let e=this.args.length,t=this.t(e-1);for(let a=0;a<e-1;a++){let i=this.l(this.it.sym(t+a)),r=this.args[a];typeof r=="number"?this.nset(i,r):this.mset(i,r)}},"px>"(){this.cv(),this.ow=!1;for(let[n,e]of[["tick",0],["sec",0],["mx",-1],["my",-1],["mb",0]])this.nset(this.it.sym(n),e);for(let n of["key","keys"])this.mset(this.it.sym(n),"")},">px"(n){this.need(1,n);let e=this.cv(),t=this.t(0);this.pictures.push({path:t,w:e.w,h:e.h,px:e.px.slice()}),this.vfs.set(t,`(a ${e.w} \xD7 ${e.h} picture)`)},"+":j,"-":j,"*":j,"/":j,"^":j,"%":j,"!!"(){this.ow=!this.ow},"=":S,"!=":S,";":S,"&":S,"==":S,"<<":S,">>":S,"<<=":S,">>=":S,l(n){this.need(2,n);let e=this.args.length,t=this.argSym(e-1),a=this.list(t);for(let i=0;i<e-1;i++)a.push(this.args[i]);this.wrote(t)},"-l"(n){this.need(1,n);let e=this.argSym(0),t=this.list(e);this.wrote(e),this.mset(xe,t.length?t.pop():"404")},"[l]"(n){this.need(3,n);let e=this.argSym(0),t=Math.trunc(this.x(1)),a=this.argSym(2);this.read(e);let i=this.list(e);t<0&&(t+=i.length),t>=0&&t<i.length&&this.mset(a,i[t])},"l="(n){this.need(3,n);let e=this.args[0],t=this.argSym(1),a=Math.trunc(this.x(2)),i=this.list(t);this.wrote(t),a<0&&(a+=i.length),a>=0&&a<i.length&&(i[a]=e)},lcopy(n){this.need(2,n);let e=this.argSym(0),t=this.argSym(1);this.read(e),this.wrote(t),this.lists[t]=this.lists[e]?.slice()},byte_find_rows:B,byte_xfind_rows:B,byte_find_many_rows:B,byte_xfind_many_rows:B,byte_walk(n){this.need(10,n);let[e,t,a,i,r]=[3,4,5,6,7].map(h=>{let p=this.argSym(h);return this.read(p),this.lists[p]}),s=this.argSym(8),l=this.argSym(9);this.ow=!1;let o=h=>{if(h===void 0||!/^\+?[0-9]+$/.test(b(h)))return NaN;let p=Number(b(h));return p<=4294967295?p:NaN},_=e?.length,d=o(this.args[2]),f=o(this.args[1]);if(s===l||!(d<_)||[t,i,r].some(h=>h?.length!==_))return;let c=this.t(0);if(!(!(f<=c.length/2)||c.length>33554432||c.length%2||/[^a-f0-9]/i.test(c))){for(;f<c.length/2;){let h=c.slice(2*f,2*f+2).toLowerCase(),p=_;for(;;){if(!p--||!(d<_))return;let u=b(e[d]).toLowerCase();if(u.length>512||u.length%2||/[^a-f0-9]/.test(u))return;let z=0;for(;z<u.length&&u.slice(z,z+2)!==h;)z+=2;if(z<u.length){d=o(a?.[o(t[d])+z/2]);break}if(d===0)break;d=o(i[d])}f++;let x=o(r[d]);if(Number.isNaN(x))return;if(x)break}this.nset(s,f),this.nset(l,d),this.ow=!0}},"l-"(n){this.need(1,n);let e=this.argSym(0);this.lists[e]=void 0,this.wrote(e)},"#l"(n){this.need(1,n);let e=this.argSym(0);this.read(e);let t=this.lists[e];this.nset(this.dest(1,A),t?t.length:0)},"/l"(n){this.need(2,n);let e=this.t(0),t=this.argSym(1),a=this.optT(2),i=a===null?e.split(/[ \n\t\r\f\v]+/).filter(Boolean):a===""?Array.from(e):e.split(a);this.lists[t]=i.map(g),this.wrote(t)},"l/"(n){this.need(2,n);let e=this.argSym(0),t=this.argSym(1),a=this.optT(2)??" ";this.read(e);let i=this.lists[e];this.mset(t,g(i?i.map(b).join(a):""))},"#s"(n){this.need(1,n);let e=Array.from(b(this.args[0])).length;this.nset(this.dest(1,A),e)},f(n){this.need(3,n);let e=this.t(0),t=this.t(2),a=this.argSym(1),i=this.vfs.get(e);if(i===void 0){if(t[0]==="r")return this.onErr(3,`f: ${e}: No such file or directory (os error 2)`),!1;i=""}t[0]==="w"&&(i=""),this.vfs.set(e,i),this.handles.set(a,{path:e,pos:t[0]==="a"?i.length:0,eof:!1})},"+f"(n){this.need(3,n);let e=this.argSym(0),t=this.x(1),a=this.argSym(2),i=this.handles.get(e);if(!i)return this.onErr(3,`+f: ${this.name(e)}: no open file`),!1;let r=this.mem[a]!==void 0?b(this.mem[a]):"",s=this.vfs.get(i.path);this.vfs.set(i.path,s.slice(0,t).padEnd(t,"\0")+r+s.slice(t+r.length))},"@f"(n){this.need(4,n);let e=this.argSym(0),t=this.x(1),a=this.x(2),i=this.argSym(3),r=this.handles.get(e);r||this.fail(`@f: ${this.name(e)}: no open file`);let s=this.vfs.get(r.path).slice(t,t+a);r.eof=s.length<a,this.mset(i,g(s))},"f-"(n){this.need(1,n),this.handles.delete(this.argSym(0))},f_(n){this.need(2,n);let e=this.argSym(0),t=this.handles.get(e);if(!t)return this.onErr(2,`f_: ${this.name(e)}: no open file`),!1;let a=this.vfs.get(t.path),i=this.t(1)+`
`;this.vfs.set(t.path,a.slice(0,t.pos)+i+a.slice(t.pos+i.length)),t.pos+=i.length},_f(n){this.need(2,n);let e=this.argSym(0),t=this.argSym(1),a=this.handles.get(e);a||this.fail(`_f: ${this.name(e)}: no open file`);let i=this.vfs.get(a.path);if(a.pos>=i.length){a.eof=!0,this.mset(t,"");return}let r=i.indexOf(`
`,a.pos);r<0&&(r=i.length);let s=i.slice(a.pos,r);a.pos=Math.min(i.length,r+1),s.endsWith("\r")&&(s=s.slice(0,-1)),this.mset(t,g(s))},"?eof"(n){this.need(1,n);let e=this.handles.get(this.argSym(0));this.mset(ae,!e||e.eof?1:0)},sys_unix(){this.nset(this.dest(0,A),Math.floor(Date.now()/1e3))},sys_unix_ms(){this.nset(this.dest(0,A),Date.now())},sys_mono_ms(){this.nset(this.dest(0,A),Math.floor(globalThis.performance.now()))},sys_pid(){this.nset(this.dest(0,A),0)},"#prng"(){let n=re(this);this.nset(this.dest(2,te),n.f64())},"`prng"(){let n="abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ",e=re(this),t=this.dest(2,te),a="";for(let i=0;i<32;i++)a+=n[Number(e.next()%52n)];this.mset(t,g(a))},"><"(n){this.need(2,n);let e=this.t(1),t=this.args[0],a=null;try{a=this.codeOf(b(t))}catch{}U(e)!==null&&(this.replNum=!0);let i=this.gen++;this.repl.has(e)||this.repl.set(e,[]);let r=!!(this.siteCode&&this.libTexts().has(this.siteCode.src));this.repl.get(e).push({val:t,code:a?{u:a}:null,gen:i,lib:r})},"("(n){this.need(1,n);let e=this.args.length-1,t=this.count(e,"(");this.args.pop();let a=Math.min(t,e);return this.frames.push(this.args.splice(0,e-a)),!1},")"(){let n=this.frames.pop();return n||this.fail("): no open frame"),this.args=n.concat(this.args),!1},"~"(){return this.args.length||this.fail("~: stack is empty"),this.runSrc(b(this.args.pop())),!1},"##"(){return this.args.push(this.args.length),!1},"//"(){},"<-"(){return!0},"<--"(){throw new W(this.args.length?Math.trunc(v(this.args[0])):0)}};function Be(n){let e=(t,a)=>n.native(t,a);e("lanes",t=>{t.args.push(t.joinedLanes("lanes").length)}),e("lane",t=>{let a=t.count(t.args.length-1,"lane");t.args.pop(),t.viewLane(a),t.args.push(...t.lanesJoined.lanes[a].args)}),e("endlane",t=>t.endView()),e("collect",t=>{for(let a of t.joinedLanes("collect"))t.args.push(...a.args)}),e("into",t=>{t.need(1,"into");let a=t.argSym(t.args.length-1);t.args.pop();let i=[];for(let r of t.joinedLanes("into"))i.push(...r.args);t.lists[a]=i,t.wrote(a)}),e("reduce",t=>{let a=b(t.pop("reduce")),i=t.joinedLanes("reduce");if(i.length){t.args.push(...i[0].args);for(let r=i.length-1;r>=1;r--)t.fs.push(t.srcFrame(a)),t.fs.push(t.hostFrame(()=>t.args.push(...i[r].args)))}}),e("lanewise",t=>{let a=b(t.pop("lanewise")),i=t.lanesJoined,r=t.joinedLanes("lanewise");t.endView();let s=t.args,l=t.state(),o=t.ow;t.fs.push(t.hostFrame(()=>{t.useState(l),t.args=s,t.laneAt=i.laneAt,t.ow=o}));for(let _=r.length-1;_>=0;_--)t.fs.push(t.hostFrame(()=>{let d=t.state();r[_]={args:t.args,st:d,w:t.laneWrites(d,i.fork)}})),t.fs.push(t.srcFrame(a)),t.fs.push(t.hostFrame(()=>{t.useState(r[_].st),t.args=r[_].args.slice(),t.laneAt=_,t.ow=o}));t.args=[]}),e("try",t=>{let a=b(t.pop("try")),i=b(t.pop("try"));t.args=[];let r=t.hostFrame(()=>{});r.catch={h:a,frames:t.frames.length,lanes:t.laneStack.length,laneAt:t.laneAt},t.fs.push(r),t.runSrc(i)})}var me={"std/all.s":`{std/all.s  the general library in one word: core, line, text, CSV, math, statistics, time, money, vec, vec3, curve, noise, dither, sequence, quat, check, archive} //
std/core.s.
std/line.s.
std/text.s.
std/csv.s.
std/math.s.
std/stats.s.
std/time.s.
std/money.s.
std/vec.s.
std/vec3.s.
std/curve.s.
std/noise.s.
std/dither.s.
std/sequence.s.
std/quat.s.
std/check.s.
std/path.s.
std/archive.s.
`,"std/archive.s":`{std/archive.s  Whole-archive inspection and verified lookup.} //
std/tar.s.
std/epub.s.
{1 frame :result \\byte_archive {~:result~} endframe} 'archiveinfo' ><
{2 frame :result \\byte_member {~:result~} endframe} 'archiveget' ><

{The host still handles oversized metadata and layouts
 outside the cursor formats. Use the original budget for the whole file.} //
{2 frame :result \\fs_archive {~:result~} endframe} 'archive.inspectExtended' ><
{3 frame :result \\fs_member {~:result~} endframe} 'archive.readExtended' ><
{{~archive.problem~} {} same} 'archive.valid' ><
{1 frame :reason@ archive.valid {~:reason~} archive.problem@? // endframe} 'archive.fail' ><
{1 archive.extended#} 'archive.extendedFormat' ><
{4096} 'archive.nameLimit' ><
{65535} 'archive.window' ><

{Only retain data for a matching name. Hold it until all later entries
 have passed their own checks. The empty member is distinct from a miss.} //
{ {~archive.name~} asbytes archive.encoded@
  {false} archive.directory@
  {~archive.encoded~} entry.directory
    {{true} archive.directory@
     {~archive.encoded~} entry.strip astext archive.name@
     {~archive.size~} 0 ne {{invalid member size} archive.fail} when} when
  {~archive.name~} asbytes bytelen archive.nameBytes#
  {~archive.nameBytes~} archive.nameLimit gt {{invalid-name} archive.fail} when
  {~archive.size~} {~archive.remaining~} gt {{invalid member size} archive.fail} when
  archive.valid not <-? //
  {~archive.remaining~} {~archive.size~} sub archive.remaining#
  0 archive.take#
  {~archive.lookup~} 1 eq
    {{~archive.directory~} {false} same
       {{~archive.name~} {~archive.wanted~} same {1 archive.take# 1 archive.found#} when} when}
    {{~archive.name~} :quoted json_quote
     {"name":~:quoted~,"directory":~archive.directory~,"size":~archive.size~,"packed":~archive.packed~,"method":"~archive.method~"}
     quote archive.entries l} if } archive.entry$

{The host can validate alternative flags, reordered
 local records and extended tar headers that the cursors cannot represent.
 Never retry a failed data check with another decoder.} //
{ {~archive.layoutError~} {invalid-name} same {archive.extendedFormat} when
  {~archive.layoutError~} {unsupported-type} same {archive.extendedFormat} when
  {~archive.layoutError~} {unsupported-flags} same {archive.extendedFormat} when
  {~archive.layoutError~} {overlapping-records} same {archive.extendedFormat} when
  {~archive.layoutError~} {directory-too-large} same {archive.extendedFormat} when
  {~archive.layoutError~} {name-work-limit} same {archive.extendedFormat} when
  {~archive.extended~} 0 eq {{~archive.layoutError~} archive.fail} when } 'archive.zipLayout' ><
{ {~archive.layoutError~} {unsupported-type} same {archive.extendedFormat} when
  {~archive.layoutError~} {unsupported-tar} same {archive.extendedFormat} when
  {~archive.extended~} 0 eq {{~archive.layoutError~} archive.fail} when } 'archive.tarLayout' ><

{A skipped ZIP member still needs the DEFLATE trailer, size and CRC.} //
{ inflatechunk {archive.windowText@} {archive.fail} if
  archive.valid not <-? //
  {~archive.windowText~} {} same <-? //
  {~archive.take~} 1 eq {~archive.windowText~} archive.windows l? //
  archive.drain.. } archive.drain$
{ archive.valid not <-? //
  {~archive.name~} {} same <-? //
  zipsize archive.size# {~index.stored~} archive.packed#
  {~index.encoding~} 8 eq {deflate} {store} drop? nip! archive.method@
  archive.entry. archive.valid not <-? //
  {~archive.size~} zipstream
    {drop archive.drain.}
    {archive.fail} if
  archive.valid not <-? //
  zipnext {archive.name@} {archive.fail} if
  archive.zipEntries.. } archive.zipEntries$
{ {zip} archive.format@
  {~archive.path~} zipopen
    {archive.name@ archive.zipEntries.}
    {archive.layoutError@ archive.zipLayout} if } archive.zip$

{Tar payloads have no CRC. Verify the padding and the entire zero tail.
 Read the selected payload in windows even if it exceeds bytecapacity.} //
{ {~archive.offset~} {~archive.stop~} ge <-? //
  {~archive.stop~} {~archive.offset~} sub archive.window min archive.count#
  {~archive.path~} {~archive.offset~} {~archive.count~} readbytes
    {{} {~archive.count~} padbytes differ {{invalid tar padding} archive.fail} when}
    {archive.fail} if
  archive.valid not <-? //
  {~archive.offset~} {~archive.count~} add archive.offset#
  archive.zeros.. } archive.zeros$
{ {~archive.offset~} {~archive.size~} ge <-? //
  {~archive.size~} {~archive.offset~} sub archive.window min archive.count#
  {~archive.offset~} {~archive.count~} tarpart {archive.windows l} {archive.fail} if
  archive.valid not <-? //
  {~archive.offset~} {~archive.count~} add archive.offset#
  archive.copy.. } archive.copy$
{ archive.valid not <-? //
  archive.names n~ :prior [l]
  {~:prior~} {~archive.encoded~} entrycheck {drop} {archive.fail} if } archive.compare$
{ tarsize archive.size# {~archive.size~} archive.packed#
  archive.entry. archive.valid not <-? //
  {~archive.encoded~} bytelen archive.nameBytes#
  archive.names :priorCount #l
  {~archive.work~} {~archive.namesSize~} add :priorCount~ {~archive.nameBytes~} mul add archive.work#
  {~archive.namesSize~} {~archive.nameBytes~} add archive.namesSize#
  {~archive.work~} bytecapacity gt {archive.extendedFormat} when
  {~archive.extended~} 1 eq <-? //
  :priorCount~ archive.compare &&&
  archive.valid not <-? //
  {~archive.encoded~} archive.names l } archive.register$
{ archive.valid not <-? //
  {~archive.name~} {} same <-? //
  archive.register.
  {~archive.extended~} 1 eq <-? //
  {~tar.position~} {~archive.extent~} gt {{truncated tar member} archive.fail} when
  archive.valid not <-? //
  {~archive.take~} 1 eq {0 archive.offset# archive.copy.} when
  archive.valid not <-? //
  {~tar.payload~} {~archive.size~} add archive.offset# {~tar.position~} archive.stop# archive.zeros.
  archive.valid not <-? //
  tarnext {archive.name@} {archive.layoutError@ archive.tarLayout} if
  {~archive.extended~} 1 eq <-? //
  archive.tarEntries.. } archive.tarEntries$
{ {tar} archive.format@ {store} archive.method@
  {~archive.extent~} tar.block mod 0 ne {{invalid tar ending} archive.fail} when
  archive.valid not <-? //
  {~archive.path~} taropen {archive.name@} {archive.layoutError@ archive.tarLayout} if
  {~archive.extended~} 1 eq <-? //
  archive.tarEntries. clear
  {~archive.extended~} 1 eq <-? //
  archive.valid not <-? //
  {~tar.position~} archive.offset# {~archive.extent~} archive.stop# archive.zeros.
  clear } archive.tar$

{A forward-only tar reader consumes complete blocks from each gzip
 window. Carry at most one partial block into the next window. The
 file cursor and stream share metadata, path and conflict checks.} //
{ {~archive.zeroBlocks~} 0 gt {{invalid tar ending} archive.fail} when
  archive.valid not <-? //
  tar.verify tar.valid {tar.metadata} when
  tar.valid not {{~tar.failure~} archive.layoutError@ archive.tarLayout} when
  tar.valid not <-?
  {~tar.length~} archive.left#
  {~tar.type~} 78 same
    {{~archive.local~} 1 eq {tar.badPax} when
     {~tar.length~} tar.paxLimit gt {archive.extendedFormat} when
     1 archive.local# {} tar.pax@}
    {tar.member. tar.valid
       {0 archive.local# 0 tar.hasPath# {~tar.current~} archive.name@ archive.register.} when} if
  tar.valid not {{~tar.failure~} archive.layoutError@ archive.tarLayout} when } archive.header$
{ {~archive.left~} tar.block min archive.partSize#
  {~tar.header~} 0 {~archive.partSize~} bytepart archive.part@
  {~archive.partSize~} tar.block lt
    {{~tar.header~} {~archive.partSize~} tar.block {~archive.partSize~} sub bytepart
     {} tar.block {~archive.partSize~} sub padbytes differ {{invalid tar padding} archive.fail} when} when
  {~archive.left~} {~archive.partSize~} sub archive.left#
  {~archive.local~} 1 eq
    {{~tar.pax~~archive.part~} tar.pax@
     {~archive.left~} 0 eq
       {0 tar.consumed# tar.records. tar.valid not {{~tar.failure~} archive.fail} when} when}
    {{~archive.take~} 1 eq {{~archive.part~} archive.windows l} when} if } archive.data$
{ archive.valid not <-? //
  {~archive.extended~} 1 eq <-? //
  {~archive.available~} {~archive.at~} sub tar.block lt <-? //
  {~archive.buffer~} {~archive.at~} tar.block bytepart tar.header@
  {~archive.at~} tar.block add archive.at#
  {~archive.left~} 0 gt {archive.data.}
    {{~tar.header~} {~tar.zero~} same {archive.zeroBlocks;} {archive.header.} if} if
  archive.blocks.. } archive.blocks$
{ archive.valid not <-? //
  {~archive.extended~} 1 eq <-? //
  inflatechunk {archive.chunk@} {archive.fail} if
  archive.valid not <-? //
  {~archive.chunk~} {} same <-? //
  {~archive.carry~~archive.chunk~} archive.buffer@
  {~archive.buffer~} bytelen archive.available#
  0 archive.at# archive.blocks.
  {~archive.buffer~} {~archive.at~} {~archive.available~} {~archive.at~} sub bytepart archive.carry@
  archive.pump.. } archive.pump$
{ {tar.gz} archive.format@ {store} archive.method@
  {~archive.path~} {~archive.budget~} gzip.fileopen {drop} {archive.fail} if
  archive.valid not <-? //
  {} tar.failure@ 0 tar.payload# 0 tar.hasPath# {} tar.block padbytes tar.zero@
  0 archive.local# 0 archive.left# 0 archive.zeroBlocks# {} archive.carry@
  archive.pump. 1 inflate.done#
  {} archive.buffer@ {} archive.chunk@
  {~archive.extended~} 1 eq <-? //
  {~archive.carry~} {} differ {{invalid tar ending} archive.fail} when
  {~archive.local~} 1 eq {{invalid-pax} archive.fail} when
  {~archive.zeroBlocks~} 2 lt {{invalid tar ending} archive.fail} when } archive.compressed$

{ 0 archive.extent# {~archive.path~} byteextent {archive.extent#} {archive.fail} if
  archive.valid not <-? //
  {~archive.extent~} {~archive.budget~} gt {{archive input exceeds budget} archive.fail} when
  archive.valid not <-? //
  {Preserve an active public cursor.} //
  {~index.selected~} {} differ {archive.extendedFormat} when
  {~tar.current~} {} differ {archive.extendedFormat} when
  {~inflate.error~} {} same {{~inflate.done~} 0 eq {archive.extendedFormat} when} when
  {~archive.extended~} 1 eq <-? //
  {~archive.path~} 0 4 readbytes {archive.signature@} {archive.fail} if
  archive.valid not <-? //
  {~archive.signature~} 0 2 bytepart 1f8b same archive.compressed.? //
  {~archive.format~} {tar.gz} same <-? //
  0 archive.isZip#
  {~archive.signature~} 504b0304 same 1 archive.isZip#? //
  {~archive.signature~} 504b0506 same 1 archive.isZip#? //
  {~archive.isZip~} 1 eq {archive.zip.} {archive.tar.} if } archive.scan$

{ {The cursor uses 32-bit offsets. Preserve wider file budgets and
   leave their range and syntax checks to the extended reader.} //
  {~archive.budget~} le32 drop not {archive.extendedFormat} when
  {~archive.extended~} 1 eq <-? //
  {~archive.budget~} 0 gt {invalid archive budget} archive.fail! //
  archive.valid not <-? //
  {~archive.budget~} archive.remaining# archive.scan. clear
  {~archive.format~} {zip} same {{} index.selected@ 0 index.bytes@} when
  {~archive.format~} {tar} same {{} tar.current@ 0 tar.length#} when
  {~archive.format~} {tar.gz} same {{} tar.current@ 0 tar.length#} when } archive.check$

{ {~archive.lookup~} 1 eq
  {{~archive.path~} {~archive.wanted~} {~archive.budget~} archive.readExtended}
  {{~archive.path~} {~archive.budget~} archive.inspectExtended} if } archive.compatible$
{ archive.windows archive.value {} l/
  {~archive.found~} 1 eq {{~archive.value~} yes} {{member not found} no} if } archive.member$
{ archive.entries :entries {,} l/
  {"format":"~archive.format~","entries":[~:entries~]} quote yes } archive.manifest$
{4 frame archive.lookup@ archive.budget@ archive.wanted@ archive.path@
    {} archive.problem@ {} archive.value@ {} archive.format@
    0 archive.found# 0 archive.extended# 0 archive.namesSize# 0 archive.work#
    archive.entries l- archive.windows l- archive.names l-
    archive.check. clear
    archive.valid
      {{~archive.extended~} 1 eq {archive.compatible.}
        {{~archive.lookup~} 1 eq {archive.member.} {archive.manifest.} if} if}
      {{~archive.problem~} no} if
    0 frame archive.entries l- archive.windows l- archive.names l-
       {} archive.value@ {} archive.windowText@
    endframe
 endframe} 'archive.read' ><
{{} swap 0 archive.read} 'archivefilelimit' ><
{1 archive.read} 'readmemberlimit' ><
{archivebudget archivefilelimit} 'archivefile' ><
{archivebudget readmemberlimit} 'readmember' ><
`,"std/bytes.s":`{std/bytes.s  Byte strings use hex pairs. Operations use byte offsets.
 Each primitive preserves earlier operands and returns a value with ow
 set or a diagnostic with ow clear. Integers use little endian order.} //
0 \\( _bytes.s~ 1 \\= \\) <-?
0 \\( 1 _bytes.s#
std/core.s.
{16 1024 mul 1024 mul} 'bytecapacity' ><
{1 \\( _bo \\to_hex {~_bo~} \\)} 'asbytes' ><
{1 \\( _bo \\from_hex {~_bo~} \\)} 'astext' ><
{2 \\( _bo \\byte_view {~_bo~} \\)} 'viewbytes' ><
{2 \\( _bo \\byte_xfind {~_bo~} \\)} 'findxor' ><
{256 viewbytes} 'reversebytes' ><
{255 viewbytes} 'invertbytes' ><
{2 \\( _bo \\byte_power {~_bo~} \\)} 'powerbytes' ><
{3 powerbytes} 'cubebytes' ><
{1 \\( _bo \\byte_square {~_bo~} \\)} 'squarebytes' ><
{4 \\( _bo \\byte_batch {~_bo~} \\)} 'batchbytes' ><
{1 \\( _bo \\byte_hist {~_bo~} \\)} 'bytehist' ><
{1 \\( _bo \\byte_len {~_bo~} \\)} 'bytelen' ><
{1 \\( _bo \\byte_deflate {~_bo~} \\)} 'deflatebytes' ><
{1 \\( _bo \\byte_inflate {~_bo~} \\)} 'inflatebytes' ><
{1 \\( _bo \\byte_gunzip {~_bo~} \\)} 'gunzip' ><
{1 \\( _bo \\byte_crc {~_bo~} \\)} 'crc32' ><
{2 frame :next \\byte_crc_extend {~:next~} endframe} 'crc32extend' ><
{1 \\( _bo \\byte_uint {~_bo~} \\)} 'levalue' ><
{1 \\( 1 _bo \\byte_le {~_bo~} \\)} 'le8' ><
{1 \\( 2 _bo \\byte_le {~_bo~} \\)} 'le16' ><
{1 \\( 4 _bo \\byte_le {~_bo~} \\)} 'le32' ><
{2 \\( _bo \\byte_cmp {~_bo~} \\)} 'byteorder' ><
{2 \\( _bo \\byte_find {~_bo~} \\)} 'findbytes' ><
{2 \\( _bo \\byte_common {~_bo~} \\)} 'commonbytes' ><
{2 \\( _bo \\byte_pad {~_bo~} \\)} 'padbytes' ><
{3 \\( _bo \\byte_slice {~_bo~} \\)} 'bytepart' ><
{3 \\( _bo \\byte_read {~_bo~} \\)} 'readbytes' ><
{5 \\( _bo \\byte_patch {~_bo~} \\)} 'patchbytes' ><
{3 \\( _bo \\byte_append {~_bo~} \\)} 'appendbytes' ><
{3 \\( _bo \\byte_publish {~_bo~} \\)} 'publishbytes' ><

{Locate EOF using one exact byte per bit of a classic archive offset.
 Only a short read indicates EOF. Preserve all other I/O failures.} //
{ {~extent.error~} {} differ <-? //
  extent.length~ extent.bit~ add extent.trial#
  {~extent.path~} extent.trial~ dec 1 readbytes
  {drop extent.trial~ extent.length#}
  {dup {invalid read length} same {drop} {extent.error@} if} if
  extent.bit~ 2 div extent.bit# } extent.probe$
{1 frame extent.path@ {} extent.error@
    0 extent.length# 2 31 pow extent.bit# 32 extent.probe &&&
    {~extent.error~} {} same {extent.length~ yes} {{~extent.error~} no} if
 endframe} 'byteextent' ><

{One or two byte unsigned LEB128 for inline record sizes and offsets.} //
{_bv~ 128 mod 128 add le8 _blo@ _bv~ _bv~ 128 mod sub 128 div le8 _bhi@
 {~_blo~~_bhi~} yes} '_blong' ><
{{varint-error} no} '_berror' ><
{Return the status of the preceding byte command as a guard input.} //
{0 \\( 0 _bok# 1 _bok#? \\// \\) _bok~} '_bstatus' ><
{{~_btest~} levalue _bv# _bv~ 16383 {>>} check {_berror}
 {_bv~ 128 {<<} check {_bv~ le8} {_blong} guard} guard} '_bvalid' ><
{1 \\( le16 _btest@ _bstatus {_bvalid} {_berror} guard \\)} 'var14' ><
{{~_bsrc~} 1 1 bytepart levalue _bhigh#
 _bhigh~ 0 {>>} check {_bhigh~ 128 {<<} check {_bhigh~ 128 mul _bfirst~ 128 sub add yes} {_berror} guard} {_berror} guard} '_bsecond' ><
{{~_bsrc~} 0 1 bytepart levalue _bfirst#
 _bfirst~ 128 {<<} check {_blen~ 1 {==} check {_bfirst~ yes} {_berror} guard}
 {_blen~ 2 {==} check {_bsecond} {_berror} guard} guard} '_bdecode' ><
{1 \\( _bsrc@ {~_bsrc~} bytelen _blen@ _bstatus {_blen~ 0 {>>} check {_bdecode} {_berror} guard} {_berror} guard \\)} 'unvar14' ><

{Canonical unsigned LEB128 for offsets below two MiB.} //
{_bnum~ 128 mod _brem# _bnum~ _brem~ sub 128 div _btop#
 _brem~ 128 add le8 _bhead@ _btop~ var14 _btail@
 {~_bhead~~_btail~} yes} '_bwide' ><
{{~_bcheck~} levalue _bnum#
 _bnum~ 2097151 {>>} check {_berror}
 {_bnum~ 16384 {<<} check {_bnum~ var14} {_bwide} guard} guard} '_b21' ><
{1 \\( le32 _bcheck@ _bstatus {_b21} {_berror} guard \\)} 'var21' ><
{{~_binput~} 0 1 bytepart levalue _bfirst21#
 _bfirst21~ 128 {<<} check {_berror}
 {{~_binput~} 1 2 bytepart unvar14 _brest@ _bstatus
 {{~_brest~} 128 mul _bfirst21~ 128 sub add yes} {_berror} guard} guard} '_bthree' ><
{1 \\( _binput@ {~_binput~} bytelen 3 {==} check
 {_bthree} {{~_binput~} unvar14} guard \\)} 'unvar21' ><

{A little-endian index with a high flag bit. Keep the index and tag
 separately addressable for links, stop states and record offsets.} //
{{tag-error} no} '_btagerr' ><
{{~_bidxhex~} levalue _bidx# {~_bflaghex~} levalue _bflag#
 _bidx~ 32768 {<<} check
 {_bflag~ 2 {<<} check {_bflag~ 32768 mul _bidx~ add le16} {_btagerr} guard}
 {_btagerr} guard} '_bpacktag' ><
{2 \\( le8 _bflaghex@ _bstatus
 {le16 _bidxhex@ _bstatus {_bpacktag} {_btagerr} guard}
 {drop _btagerr} guard \\)} 'tag15' ><
{{~_bword~} levalue _braw# _braw~ 32768 mod _bidx#
 _bidx~ _braw~ _bidx~ sub 32768 div yes} '_bunpacktag' ><
{1 \\( _bword@ {~_bword~} bytelen _blength@ _bstatus
 {_blength~ 2 {==} check {_bunpacktag} {_btagerr} guard}
 {_btagerr} guard \\)} 'untag15' ><
\\)
`,"std/check.s":`{std/check.s  checks beside the code: each prints ok or what it got, and checked prints the tally} //
0 \\( _check.s~ 1 \\= \\) <-?
0 \\(  1 _check.s#
std/core.s.
0 _cp#  0 _cf#

{2 \\( _cw@ _cg@ 0 \\( _cp; \\) ok \\> \\)}                                        '_ckok' ><
{2 \\( _cw@ _cg@ 0 \\( _cf; \\) fail got {~_cg~} want {~_cw~} \\> \\)}          '_ckbad' ><
{_cw@ _cg@ {~_cg~} {~_cw~} same {~_cg~} {~_cw~} _ckok? _ckbad!}             'expect' ><   {got want \u2192 : ok when the same text} //
{_cw@ _cg@ {~_cg~} {~_cw~} eq {~_cg~} {~_cw~} _ckok? _ckbad!}               'expectn' ><  {got want \u2192 : ok when equal as numbers} //
{_cq@ {~_cq~} \\~ yes? no! 1 0 drop? nip! 1 _ckb@ _cka@ {~_cka~} {~_ckb~} _ckok? _ckbad!}   'assert' ><  {\u2026 q \u2192 \u2026 : ok when q leaves ow true} //
{0 \\( checked _cp~ ok _cf~ failed \\> \\) 0 _cp# 0 _cf#}                   'checked' ><  {: print the tally and start a new one} //

\\)
`,"std/color.s":`{std/color.s  Display bytes at the edges, normalized linear RGB for mixing.} //
0 \\( _color.s~ 1 \\= \\) <-?
0 \\( 1 _color.s#
std/curve.s.
std/bytes.s.

{saturate dup 0.04045 le {12.92 div} {0.055 add 1.055 div 2.4 pow} if} 'srgblinear' ><
{saturate dup 0.0031308 le {12.92 mul} {1 2.4 div pow 1.055 mul 0.055 sub} if} 'linearsrgb' ><
{255 div srgblinear} '_colIn' ><
{linearsrgb 255 mul round} '_colOut' ><
{_colB@ _colG@ _colIn {~_colG~} _colIn {~_colB~} _colIn} 'rgblinear' ><  {R G B bytes \u2192 linear r g b} //
{_colB@ _colG@ _colOut {~_colG~} _colOut {~_colB~} _colOut} 'rgbbytes' ><  {linear r g b \u2192 R G B bytes} //
{rgbbytes le8 _colB@ le8 _colG@ le8 _colR@ {~_colR~~_colG~~_colB~}} 'rgbhex' ><
{0.0722 mul _colY@ 0.7152 mul {~_colY~} add _colY@ 0.2126 mul {~_colY~} add} 'luminance' ><
{saturate _colT@ _colB2@ _colG2@ _colR2@ _colB1@ _colG1@
 {~_colR2~} {~_colT~} lerp
 {~_colG1~} {~_colG2~} {~_colT~} lerp
 {~_colB1~} {~_colB2~} {~_colT~} lerp} 'rgbmix' ><  {background RGB foreground RGB opacity \u2192 linear RGB} //
\\)
`,"std/core.s":`{std/core.s  stack words, line arithmetic, conditions, quotations, loops} //
0 \\( _core.s~ 1 \\= \\) <-?
0 \\(  1 _core.s#

{Name the two frame instructions once. Later replacements of the
 punctuation do not change the meaning of these words.} //
{\\(}                                    'frame'    ><   {\u2026 values n \u2192 values} //
{\\)}                                    'endframe' ><   {results \u2192 \u2026 results} //

{stack} //
{_a@}                                  'drop' ><   {a \u2192} //
{_a@ {~_a~} {~_a~}}                    'dup' ><    {a \u2192 a a} //
{_a@ _b@ {~_a~} {~_b~}}                'swap' ><   {a b \u2192 b a} //
{_a@ _b@ {~_b~} {~_a~} {~_b~}}         'over' ><   {a b \u2192 a b a} //
{_c@ _b@ _a@ {~_b~} {~_c~} {~_a~}}     'rot' ><    {a b c \u2192 b c a} //
{_a@ _b@ {~_a~}}                       'nip' ><    {a b \u2192 b} //
{_b@ _a@ {~_b~} {~_a~} {~_b~}}         'tuck' ><   {a b \u2192 b a b} //
{\\//}                                  'clear' ><  {\u2026 \u2192} //
{\\##}                                  'depth' ><  {\u2026 \u2192 \u2026 n} //

{line arithmetic: the top two values become one, the rest of the line stays} //
{2 \\( _R \\+ _R~ \\)}                    'add' ><    {a b \u2192 a+b} //
{2 \\( _R \\- _R~ \\)}                    'sub' ><    {a b \u2192 a-b} //
{2 \\( _R \\* _R~ \\)}                    'mul' ><    {a b \u2192 a\xD7b} //
{2 \\( _R \\/ _R~ \\)}                    'div' ><    {a b \u2192 a\xF7b} //
{2 \\( _R \\% _R~ \\)}                    'mod' ><    {a b \u2192 a mod b} //
{2 \\( _R \\^ _R~ \\)}                    'pow' ><    {a b \u2192 a^b} //
{1 \\( -1 _R \\* _R~ \\)}                 'neg' ><    {a \u2192 -a} //
{1 \\( 1 _R \\+ _R~ \\)}                  'inc' ><    {a \u2192 a+1} //
{1 \\( 1 _R \\- _R~ \\)}                  'dec' ><    {a \u2192 a-1} //
{1 \\( _a@ {~_a~} 0 \\<< {~_a~} neg? \\)}                                    'abs' ><  {a \u2192 |a|} //
{2 \\( _b@ _a@ {~_a~} {~_b~} \\<< {~_a~} {~_b~} drop? nip! \\)}              'min' ><  {a b \u2192 smaller} //
{2 \\( _b@ _a@ {~_a~} {~_b~} \\>> {~_a~} {~_b~} drop? nip! \\)}              'max' ><  {a b \u2192 larger} //

{conditions: the top two values are compared and removed, ow holds the answer} //
{2 \\( \\<< \\)}                          'lt' ><     {a b \u2192 : ow = a<b} //
{2 \\( \\>> \\)}                          'gt' ><     {a b \u2192 : ow = a>b} //
{2 \\( \\<<= \\)}                         'le' ><     {a b \u2192 : ow = a\u2264b} //
{2 \\( \\>>= \\)}                         'ge' ><     {a b \u2192 : ow = a\u2265b} //
{2 \\( \\== \\)}                          'eq' ><     {a b \u2192 : ow = a=b as numbers} //
{2 \\( \\== \\!! \\)}                      'ne' ><     {a b \u2192 : ow = a\u2260b as numbers} //
{2 \\( \\= \\)}                           'same' ><   {a b \u2192 : ow = same text} //
{2 \\( \\!= \\)}                          'differ' >< {a b \u2192 : ow = different text} //
{\\!!}                                  'not' ><    {: ow = not ow} //
{0 \\( 0 0 \\== \\)}                      'yes' ><    {: ow = true} //
{0 \\( 1 0 \\== \\)}                      'no' ><     {: ow = false} //

{quotations: a brace literal is code waiting; ~ runs it on the line} //
{\\~}                                   'call' ><   {\u2026 q \u2192 \u2026} //
{drop? nip! \\~}                        'if' ><     {\u2026 t f \u2192 \u2026 : run t when ow, else f} //
{{} if}                                'when' ><   {\u2026 q \u2192 \u2026 : run q when ow} //
{{} swap if}                           'unless' >< {\u2026 q \u2192 \u2026 : run q unless ow} //
{_t@ \\## _d@ 0 \\( {~_d~} 0 \\>> \\) dup? 1 0 drop? nip! \\( {~_t~} \\~ \\// \\)}   'test' ><   {\u2026 q \u2192 \u2026 : run q on a copy of the top value; only its ow remains} //
{_q2@ _q1@ {~_q2~} {~_q1~} test 1 \\( when \\// \\)}    'and' ><  {p q \u2192 : ow = p and q, q tested only after p} //
{_q2@ _q1@ {~_q2~} {~_q1~} test 1 \\( unless \\// \\)}  'or' ><   {p q \u2192 : ow = p or q} //
{_q@ _x@ 0 \\( {~_x~} _dip \\l \\) {~_q~} \\~ 0 \\( _dip \\-l \\) {~$~}}       'dip' ><   {\u2026 x q \u2192 \u2026 x : run q under x} //
{_q@ dup {~_q~} dip}                                                   'keep' ><  {x q \u2192 q(x) x} //
{_q@ _p@ {~_q~} swap {~_p~} keep rot \\~}                               'bi' ><    {x p q \u2192 p(x) q(x)} //

{loops: control state lives in lists, so loops nest} //
{0 \\( _tn -1 _k \\[l] {~_k~} 0 \\>> \\) _times1..?} _times$
{0 \\( {~_k~} 1 _K \\- {~_K~} _tn -1 \\l= _tq -1 _c \\[l] {~_c~} \\) \\~ _times..} _times1$
{_n@ _q@ 0 \\( {~_q~} _tq \\l {~_n~} _tn \\l \\) _times.. 0 \\( _tq \\-l _tn \\-l \\)}    'times' ><  {\u2026 q n \u2192 \u2026 : run q n times on the line} //

{0 \\( _wc -1 _c \\[l] {~_c~} \\) test _while1..?} _while$
{0 \\( _wb -1 _c \\[l] {~_c~} \\) \\~ _while..} _while1$
{_b@ _c@ 0 \\( {~_c~} _wc \\l {~_b~} _wb \\l \\) _while.. 0 \\( _wc \\-l _wb \\-l \\)}    'while' ><  {\u2026 c b \u2192 \u2026 : while c tests true run b} //

{_c@ _b@ 0 \\( {~_b~} _uq \\l {~_c~} _uc \\l \\) _untilgo.. 0 \\( _uq \\-l _uc \\-l \\)}  'until' ><  {\u2026 b c \u2192 \u2026 : run b, then again until c tests true} //
{0 \\( _uq -1 _c \\[l] {~_c~} \\) \\~ 0 \\( _uc -1 _c \\[l] {~_c~} \\) test _untilgo..!} _untilgo$

{private names for the library's own quotations, which run where they are called} //
{_a@ {~_a~} {~_a~}}                    '_dup' ><
{_a@ _b@ {~_a~} {~_b~}}                '_swap' ><
{_a@ _b@ {~_b~} {~_a~} {~_b~}}         '_over' ><
{2 \\( _R \\+ _R~ \\)}                    '_add' ><
{2 \\( _R \\* _R~ \\)}                    '_mul' ><
{1 \\( 1 _R \\+ _R~ \\)}                  '_inc' ><
{2 \\( _b@ _a@ {~_a~} {~_b~} \\<< {~_a~} {~_b~} drop? nip! \\)}              '_min' ><
{2 \\( _b@ _a@ {~_a~} {~_b~} \\>> {~_a~} {~_b~} drop? nip! \\)}              '_max' ><
{2 \\( _R \\- _R~ \\)}                    '_sub' ><
{2 \\( _R \\/ _R~ \\)}                    '_div' ><

\\)
`,"std/csv.s":`{std/csv.s  One document, zero-based row access and a sequential cursor.
 State 0 begins a field, 1 is plain text, 2 quoted, 3 after a quote.} //
0 \\( _csv.s~ 1 \\= \\) <-?
0 \\( 1 _csv.s#
std/text.s.
0d _csvcr \\from_hex
0 _csvn# 0 _csvpos# {} _csverr@

{1 \\( {"} {""} subst _csvquoted@ {"~_csvquoted~"} \\)} 'csvfield' ><
{{csvfield} map {,} joinwith} 'csvrow' ><

{_csvbuf _csvtext {} \\l/ {~_csvtext~} _csvcells \\l
 _csvbuf \\l- 0 _csvstate#} '_csvpush' ><
{_csvpush _csvcells _csvend \\#l _csvend~ _csvbounds \\l
 _csvn; 0 _csvpending#} '_csvfinish' ><
{{~_csvch~} {"} same {3 _csvstate#} {{~_csvch~} _csvbuf \\l} if} '_csvinside' ><
{_csvstate~ 0 eq {2 _csvstate#}
 {_csvstate~ 3 eq {{"} _csvbuf \\l 2 _csvstate#}
 {{unexpected-quote} _csverr@} if} if} '_csvquote' ><
{1 _csvpending#
 {~_csvch~} {,} same {_csvpush}
 {{~_csvch~} {"} same {_csvquote}
 {_csvstate~ 3 eq {{after-quote} _csverr@}
 {{~_csvch~} _csvbuf \\l 1 _csvstate#} if} if} if} '_csvplain' ><
{_csvstate~ 2 eq {_csvinside}
 {{~_csvch~} {~_csvcr~} same {_csvfinish 1 _csvskip#}
 {{~_csvch~} {~_nl~} same {_csvfinish} {_csvplain} if} if} if} '_csvstep' ><
{{~_csverr~} {} same
 {_csvchars n~ _csvch \\[l]
 _csvskip~ 1 eq {0 _csvskip# {~_csvch~} {~_nl~} differ {_csvstep} when}
 {_csvstep} if} when} _csvparse$
{_csvcells \\l- _csvbounds \\l- 0 _csvbounds \\l
 0 _csvn# 0 _csvpos#} '_csvclear' ><
{1 \\( _csvsrc@ _csvclear _csvbuf \\l- {} _csverr@
 0 _csvskip# 0 _csvpending# 0 _csvstate#
 {~_csvsrc~} _csvchars {} \\/l {} _csvsrc@ _csvchars _csvlen \\#l
 _csvlen~ _csvparse \\&&& _csvchars \\l-
 _csvstate~ 2 eq {{unclosed-quote} _csverr@} when
 {~_csverr~} {} same {_csvpending~ 1 eq {_csvfinish} when}
 {_csvclear _csvbuf \\l-} if {~_csverr~} {} same \\)} 'csvload' ><
{_csvcells _csvstart~ n~ add _csvval \\[l] {~_csvval~} _csvout \\l} _csvcopy$
{_csvout \\l- 0 _csvok#
 _csvindex~ 0 ge {_csvindex~ _csvn~ lt {_csvindex~ 1 mod 0 eq
 {_csvbounds _csvindex~ _csvstart \\[l] _csvbounds _csvindex~ inc _csvstop \\[l]
 _csvstop~ _csvstart~ sub _csvcopy \\&&& 1 _csvok#} when} when} when} '_csvread' ><
{1 \\( _csvarg@ {~_csvarg~} 4 _csvcheck \\byte_le {{~_csvarg~} _csvindex#} {-1 _csvindex#} if _csvread \\) _csvout spill _csvok~ 1 eq} 'csvat' ><
{0 \\( _csvpos~ _csvindex# _csvread _csvok~ 1 eq {_csvpos;} when \\)
 _csvout spill _csvok~ 1 eq} 'csvnext' ><
{0 \\( 0 _csvpos# \\)} 'csvrewind' ><
{_csvn~} 'csvcount' ><
{{~_csverr~}} 'csverror' ><
\\)
`,"std/curve.s":`{std/curve.s  scalar ranges, easing and bounded motion} //
0 \\( _curve.s~ 1 \\= \\) <-?
0 \\( 1 _curve.s#
std/math.s.

{0 1 clamp} 'saturate' ><   {x \u2192 x clipped to the unit interval} //
{_cub@ _cua@ {~_cua~} sub {~_cub~} {~_cua~} sub
 dup 0 eq {drop drop 0} {div} if} 'unlerp' ><   {x a b \u2192 fraction along a to b, zero for equal endpoints} //
{_cod@ _coc@ unlerp _cot@ {~_coc~} {~_cod~} {~_cot~} lerp} 'remap' ><   {x a b c d \u2192 map a..b to c..d, allowing extrapolation} //
{_cod@ _coc@ unlerp saturate _cot@ {~_coc~} {~_cod~} {~_cot~} lerp} 'remapclamp' ><   {x a b c d \u2192 bounded remap} //

{saturate dup sq swap 2 mul 3 swap sub mul} 'smooth' ><   {t \u2192 cubic ease with flat endpoints} //
{saturate _cst@ {~_cst~} sq {~_cst~} mul
 {~_cst~} 6 mul 15 sub {~_cst~} mul 10 add mul} 'smoother' ><   {t \u2192 quintic ease with flat first and second derivatives at both ends} //
{unlerp smooth} 'smoothstep' ><   {x a b \u2192 eased fraction along a to b} //
{unlerp smoother} 'smootherstep' ><   {x a b \u2192 quintic eased fraction along a to b} //
{0 max _cdelta@ over sub {~_cdelta~} neg {~_cdelta~} clamp add} 'approach' ><   {current target step \u2192 move toward target without overshooting} //

{frac 2 mul 1 sub abs 1 swap sub} 'pingpong' ><   {phase \u2192 triangle, one cycle per unit} //
{frac 0.5 add frac 0.5 sub} 'wrapturn' ><   {turns \u2192 signed turns in [-0.5,0.5)} //
{swap sub wrapturn} 'turndelta' ><   {from to \u2192 shortest signed displacement in turns} //
{_cft@ over swap turndelta {~_cft~} mul add frac} 'turnlerp' ><   {from to t \u2192 interpolate across the wrap, returning [0,1)} //
\\)
`,"std/datum.s":`{std/datum.s  datum cubes: a value of 24 bits, red green blue, and its bits by number} //
std/core.s.
0 \\( _datum.s~ 1 \\= \\) <-?
0 \\(  1 _datum.s#

{bytes} //
{dup 65536 mod sub 65536 div}          'red' ><    {v \u2192 red byte} //
{65536 mod dup 256 mod sub 256 div}    'green' ><  {v \u2192 green byte} //
{256 mod}                              'blue' ><   {v \u2192 blue byte} //
{swap 256 mul add swap 65536 mul add}  'rgb' ><    {r g b \u2192 v} //

{bits} //
{2 swap pow div dup 1 mod sub 2 mod}   'bitof' ><  {v n \u2192 bit n of v} //
{_n@ _v@ {~_v~} {~_v~} {~_n~} bitof 2 mul neg inc 2 {~_n~} pow mul add}   'flip' ><   {v n \u2192 v with bit n toggled} //
`,"std/dither.s":`{Ordered dithering on an eight by eight tile. Each pair of coordinate
 bits picks a quadrant. The lowest bits contribute the highest weight.} //
std/core.s.

{2 frame :vertical@ :horizontal@
    :horizontal~ :vertical~ add 2 mod 2 mul :vertical~ add
 endframe} 'bayer.quadrant' ><

{2 frame :y@ :x@
    :x~ 2 mod :y~ 2 mod bayer.quadrant :coarse#
    :x~ 4 mod 2 ge {1} {0} if :middleX#
    :y~ 4 mod 2 ge {1} {0} if :middleY#
    :middleX~ :middleY~ bayer.quadrant :middle#
    :x~ 8 mod 4 ge {1} {0} if :fineX#
    :y~ 8 mod 4 ge {1} {0} if :fineY#
    :fineX~ :fineY~ bayer.quadrant :fine#
    :coarse~ 4 mul :middle~ add 4 mul :fine~ add
 endframe} 'bayer8' ><                   {x y \u2192 rank from 0 through 63} //

{Compare the remainder with the center of each rank interval.
 Cross multiplication keeps the entire calculation integral.} //
{3 frame :spacing@ :rank@ :value@
    :value~ dup 0 lt {drop 0} {} if
            dup 255 gt {drop 255} {} if :byte#
    :spacing~ dup 1 lt {drop 1} {} if :positive#
    :positive~ 255 :positive~ mod 0 gt {drop 1} {} if :step#
    :byte~ :step~ mod :remainder#
    :byte~ :remainder~ sub :lower#
    :rank~ 2 mul inc :step~ mul :threshold#
    :remainder~ 128 mul :threshold~ ge {1} {0} if :rise#
    :lower~ :rise~ :step~ mul add
 endframe} 'dither.channel' ><           {value rank spacing \u2192 display byte} //

{4 frame :spacing@ :y@ :x@ :value@
    :x~ :y~ bayer8 :rank#
    :value~ :rank~ :spacing~ dither.channel
 endframe} 'dither8' ><                  {value x y spacing \u2192 display byte} //

{Use one rank for all three channels to preserve neutral grays.} //
{6 frame :spacing@ :y@ :x@ :blue@ :green@ :red@
    :x~ :y~ bayer8 :rank#
    :red~   :rank~ :spacing~ dither.channel :outRed#
    :green~ :rank~ :spacing~ dither.channel :outGreen#
    :blue~  :rank~ :spacing~ dither.channel :outBlue#
    :outRed~ :outGreen~ :outBlue~
 endframe} 'ditherrgb' ><                {r g b x y spacing \u2192 r g b} //
`,"std/entries.s":`{Shared archive member names. Work on encoded bytes, never evaluate paths.} //
0 \\( _entries.s~ 1 \\= \\) <-?
0 \\( 1 _entries.s#
std/bytes.s.
{{~_apath~} swap findbytes 0 ge {1 _abad#} when} '_aforbid' ><
{1 \\( asbytes _aname@ 0 _abad#
 {2f~_aname~2f} _apath@
 00 _aforbid 5c _aforbid 3a _aforbid 2f2f _aforbid
 2f2e2f _aforbid 2f2e2e2f _aforbid
 _abad~ 0 eq {{~_aname~} yes} {{invalid-name} no} if \\)} 'entryname' ><
{Keep one trailing slash on directory keys for pairwise checks.
 A directory may contain children. A regular file may not. Strip
 the marker only for validation, display and member selection.} //
{1 frame :path@
    {~:path~} bytelen :width#
    {~:path~} {~:width~} dec 1 bytepart 2f same
 endframe} 'entry.directory' ><
{1 frame :path@
    {~:path~} 0 {~:path~} bytelen 1 sub bytepart
 endframe} 'entry.strip' ><
{2 frame :directory@ :encoded@
    {~:encoded~} {~:directory~} 1 eq
      {dup entry.directory {entry.strip} when} when
    astext {entryname} {drop {invalid-name} no} if
 endframe} 'entry.validate' ><
{2 \\( _anew@ _aold@ {} _aerr@
 {~_aold~} {~_anew~} same {{duplicate-name} _aerr@} when
 {~_aold~} {~_anew~2f} findbytes 0 eq {{path-conflict} _aerr@} when
 {~_anew~} {~_aold~2f} findbytes 0 eq {{path-conflict} _aerr@} when
 {~_aerr~} {~_aerr~} {} same \\)} 'entrycheck' ><
\\)
`,"std/epub.s":`{std/epub.s  Reflowable EPUB 3 books. Chapters accept plain UTF-8 text.
 Build the container on demand and restore any unrelated ZIP builder.} //
0 \\( _epub.s~ 1 \\= \\) <-?
0 \\( 1 _epub.s#
std/zip.s.
std/text.s.
{1 \\( {&} {&amp;} subst {<} {&lt;} subst {>} {&gt;} subst
 {"} {&quot;} subst {'} {&apos;} subst \\)} 'xmlescape' ><
{0 \\( {~_eerr~} \\)} 'epuberror' ><
{0 \\( _en~ \\)} 'epubcount' ><
{{~_eerr~} {} same} '_eok' ><
{4 \\( xmlescape _eauthor@ xmlescape _etitle@ xmlescape _elang@ xmlescape _eid@
 {} _eerr@ 0 _en# _echapters \\l- _etoc \\l- _eitems \\l- _espine \\l-
 {} _ecover@ {} _estyle@ {} _ecitem@ {} _esitem@
 {~_eid~} {} same {{missing-id} _eerr@} when
 {~_elang~} {} same {{missing-language} _eerr@} when
 {~_etitle~} {} same {{missing-title} _eerr@} when _eok \\)} 'epubnew' ><
{1 \\( _estyle@ _eok \\)} 'epubstyle' ><
{1 \\( _ecover@ _eok
 {{~_ecover~} 0 8 bytepart {89504e470d0a1a0a} same
 {} {{expected-png} _eerr@} if} when _eok \\)} 'epubcover' ><
{2 \\( xmlescape {~_nl~} {</p><p>} subst _ebody@ xmlescape _eheading@
 _eok {{~_eheading~} {} same {{missing-heading} _eerr@} when} when
 _eok {_en;
 {<section><h1>~_eheading~</h1><p>~_ebody~</p></section>} _echapters \\l
 {<li><a href="ch~_en~.xhtml">~_eheading~</a></li>} _etoc \\l
 {<item id="ch~_en~" href="ch~_en~.xhtml" media-type="application/xhtml+xml"/>} _eitems \\l
 {<itemref idref="ch~_en~"/>} _espine \\l} when {} _ebody@ _eok \\)} 'epubchapter' ><
{zip.names _eoldnames \\lcopy zip.records _eoldlocal \\lcopy zip.directory _eoldcentral \\lcopy
 {~zip.failure~} _eolderr@ zip.entries~ _eoldn# zip.offset~ _eoldoff# zip.directorySize~ _eoldsize#
 zip.compress~ _eoldmode# zipnew} '_epush' ><
{_eoldnames zip.names \\lcopy _eoldlocal zip.records \\lcopy _eoldcentral zip.directory \\lcopy
 _eoldnames \\l- _eoldlocal \\l- _eoldcentral \\l-
 {~_eolderr~} zip.failure@ _eoldn~ zip.entries# _eoldoff~ zip.offset# _eoldsize~ zip.directorySize#
 _eoldmode~ zip.compress#} '_epop' ><
{_echapters n~ _ech \\[l] n~ inc _eindex#
 {EPUB/ch~_eindex~.xhtml}
 {~_ehead~<title>~_etitle~ \u2014 ~_eindex~</title></head><body>~_ech~</body></html>} ziptext} _eputchapter$
{_epush
 {mimetype} {application/epub+zip} ziptext zipcompress
 {META-INF/container.xml}
 {<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="EPUB/book.opf" media-type="application/oebps-package+xml"/></rootfiles></container>} ziptext
 {} _elink@ {} _esitem@ {} _ecitem@
 {~_estyle~} {} differ
 {{EPUB/style.css} {~_estyle~} ziptext
  {<link rel="stylesheet" href="style.css" type="text/css"/>} _elink@
  {<item id="style" href="style.css" media-type="text/css"/>} _esitem@} when
 {~_ecover~} {} differ
 {{EPUB/cover.png} {~_ecover~} zipadd
  {<item id="cover" href="cover.png" media-type="image/png" properties="cover-image"/>} _ecitem@} when
 {<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" lang="~_elang~" xml:lang="~_elang~"><head>~_elink~} _ehead@
 _en~ _eputchapter \\&&&
 _etoc _enav {} \\l/ _eitems _emanifest {} \\l/ _espine _erefs {} \\l/
 {EPUB/nav.xhtml}
 {~_ehead~<title>~_etitle~</title></head><body><nav epub:type="toc"><h1>~_etitle~</h1><ol>~_enav~</ol></nav></body></html>} ziptext
 {EPUB/book.opf}
 {<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="bookid">
<metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
<dc:identifier id="bookid">~_eid~</dc:identifier><dc:language>~_elang~</dc:language>
<dc:title>~_etitle~</dc:title><dc:creator>~_eauthor~</dc:creator>
<meta property="dcterms:modified">2000-01-01T00:00:00Z</meta></metadata>
<manifest><item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>~_ecitem~~_esitem~~_emanifest~</manifest>
<spine>~_erefs~</spine></package>} ziptext
 zipbytes _ebook@ ziperror _eerr@ _epop} '_epack' ><
{0 \\( _eok {_en~ 0 eq {{empty-book} _eerr@} when} when
 _eok {_epack {~_ebook~} {} _ebook@} {{}} if _eok \\)} 'epubbytes' ><
{1 \\( _edest@ epubbytes {_efile@ {~_edest~} {-} {~_efile~} publishbytes
 {drop} {_eerr@} if {} _efile@} {drop} if _eok \\)} 'epubsave' ><
{call-epubnew} _eerr@ 0 _en#
\\)
`,"std/field.s":`{std/field.s  Planar signed distances. Negative inside, zero on the edge.
 Pass local coordinates and nonnegative half sizes.} //
0 \\( _field.s~ 1 \\= \\) <-?
0 \\( 1 _field.s#
std/vec.s.
std/curve.s.

{_sdr@ vlen {~_sdr~} 0 max sub} 'sdcircle' ><  {x y radius \u2192 distance} //
{_sdhy@ _sdhx@ abs {~_sdhy~} 0 max sub _sdy@
 abs {~_sdhx~} 0 max sub _sdx@
 {~_sdx~} 0 max {~_sdy~} 0 max vlen
 {~_sdx~} {~_sdy~} max 0 min add} 'sdbox' ><  {x y halfWidth halfHeight \u2192 distance} //
{_sdr@ _sdey@ _sdex@ _sdby@ _sdbx@ vdup
 {~_sdbx~} {~_sdby~} {~_sdex~} {~_sdey~} vclosest vdist
 {~_sdr~} 0 max sub} 'sdcapsule' ><  {x y ax ay bx by radius \u2192 distance} //
{min} 'sdunion' ><  {a b \u2192 either shape} //
{max} 'sdintersect' ><  {a b \u2192 common region} //
{neg max} 'sdcut' ><  {a b \u2192 a with b removed} //
{0 max _sdw@ abs {~_sdw~} 0.5 mul sub} 'sdstroke' ><  {distance width \u2192 centered outline distance} //
{dup 0 gt {div 0.5 swap sub saturate} {drop 0 le {1} {0} if} if}
 'sdcover' ><  {distance pixelWidth \u2192 linear edge coverage, hard edge for zero width} //

{Repeat about the origin. Keep the integer cell for per-tile variation.
 A zero period leaves the coordinate alone.} //
{abs _tfp@ {~_tfp~} 0 eq {0}
 {dup {~_tfp~} div round _tfi@
  {~_tfi~} {~_tfp~} mul sub {~_tfi~}} if} 'tileaxis' ><  {x period \u2192 local cell} //
{tileaxis _tfid@ {~_tfid~} 2 mod 1 eq neg? {~_tfid~}} 'mirroraxis' ><

{Keep the outer bounds fixed as the corner radius grows.} //
{_tfr@ 0 max _tfh@ 0 max _tfw@
 {~_tfr~} 0 {~_tfw~} {~_tfh~} min clamp _tfr@
 {~_tfw~} {~_tfr~} sub {~_tfh~} {~_tfr~} sub sdbox
 {~_tfr~} sub} 'sdroundbox' ><  {x y halfWidth halfHeight radius \u2192 distance} //

{Polynomial smooth minimum. Beyond the blend width use the nearer shape.} //
{_tfk@ _tfb@ _tfa@ {~_tfa~} {~_tfb~} min
 {~_tfk~} 0 gt
 {{~_tfa~} {~_tfb~} sub abs {~_tfk~} div 1 swap sub 0 max sq
  {~_tfk~} 0.25 mul mul sub} when} 'sdblend' ><  {a b width \u2192 smooth union} //
\\)
`,"std/flatgem.s":`{std/flatgem.s  Lazy value index for the current FlatsDB workspace.
 Order by score, measured length, then unsigned key bytes.} //
0 \\( _flatgem.s~ 1 \\= \\) <-?
0 \\( 1 _flatgem.s#
std/flatsdb.s.

{The host counts bytes. Slang gives the histogram its interpretation.} //
{_gbyte~ _gbase~ sub _gcount~ mul _gordval~ add _gordval#
 _gletters~ _gcount~ add _gletters#} '_gletter' ><
{n~ 2 mul _gi# _ghist _gi~ _gbyte \\[l] _ghist _gi~ inc _gcount \\[l]
 _gbyte~ inc _gcount~ mul _gbs~ add _gbs#
 _gbytes~ _gcount~ add _gbytes#
 _gbyte~ 65 ge {_gbyte~ 90 le {64 _gbase# _gletter} when} when
 _gbyte~ 97 ge {_gbyte~ 122 le {96 _gbase# _gletter} when} when} _gpaircount$
{0 _gordval# 0 _gletters# 0 _gbs# 0 _gbytes#
 {~_gvalue~} bytehist _gpairs@ {~_gpairs~} {} differ
 {{~_gpairs~} _ghist \\/l _ghist _glen \\#l _glen~ 2 div _gpaircount \\&&&} when} '_gmeasure' ><
{_gmode~ 1 eq {_gordval~} {_gletters~ 27 mul _gordval~ sub} if
 65536 mul _gletters~ add} '_galpha' ><
{_gmode~ 3 eq {_gbs~} {_gbytes~ 257 mul _gbs~ sub} if
 65536 mul _gbytes~ add} '_gbinary' ><
{n~ _grow# _fvalues _grow~ _gvalue \\[l] _gmeasure
 _gmode~ 3 lt {_galpha} {_gbinary} if _granks \\l _grow~ _gorder \\l} _gindexrow$

{Stable bottom-up merge. Equal ranks retain the original key order.} //
{_gorder _gl~ _gleft \\[l] _gleft~ _gtemp \\l _gl;} '_gtakeleft' ><
{_gorder _gr~ _gright \\[l] _gright~ _gtemp \\l _gr;} '_gtakeright' ><
{_gorder _gl~ _gleft \\[l] _gorder _gr~ _gright \\[l]
 _granks _gleft~ _grankl \\[l] _granks _gright~ _grankr \\[l]
 _grankl~ _grankr~ le {_gtakeleft} {_gtakeright} if} '_gcompare' ><
{_gl~ _gm~ ge {_gtakeright}
 {_gr~ _ge~ ge {_gtakeleft} {_gcompare} if} if} _gmergeone$
{_gstart~ _gl# _gl~ _gwidth~ add _fn~ min _gm# _gm~ _gr#
 _gr~ _gwidth~ add _fn~ min _ge#
 _ge~ _gstart~ sub _gmergeone \\&&& _ge~ _gstart#} '_gmerge' ><
{_gtemp n~ _gcopyid \\[l] _gcopyid~ _gorder n~ \\l=} _gcopy$
{0 _gstart# _gtemp \\l- {_gstart~ _fn~ lt} {_gmerge} while
 _fn~ _gcopy \\&&& _gwidth~ 2 mul _gwidth#} '_gpass' ><
{_granks \\l- _gorder \\l- _fn~ _gindexrow \\&&&
 1 _gwidth# {_gwidth~ _fn~ lt} {_gpass} while _gmode~ _gemvalid#} '_gbuild' ><

{Two lower bounds enclose the inclusive score interval.} //
{_gl~ _gr~ lt {_gl~ _gr~ add _gs#
 _gs~ _gs~ 2 mod sub 2 div _gm#
 _gorder _gm~ _gid \\[l] _granks _gid~ _grank \\[l]
 _grank~ _gtarget~ lt {_gm~ inc _gl#} {_gm~ _gr#} if} when} _gprobe$
{65536 mul _gtarget# 0 _gl# _fn~ _gr# 12 _gprobe \\&&& _gl~} '_gbound' ><
{_gfirst~ n~ add _gpos# _gorder _gpos~ _gid \\[l]
 _granks _gid~ _grank \\[l] _fkeys _gid~ _gkey \\[l]
 _grank~ _grank~ 65536 mod sub 65536 div _gresults \\l
 _gtext~ 1 eq {{~_gkey~} astext {_gresults \\l} {drop {invalid-utf8} _ffail} if}
 {{~_gkey~} _gresults \\l} if} _gresult$
{{os 1 ordinal 1 rs 2 reverse 2 bs 3 bytesum 3 ibs 4 inverse 4} {~_gmname~} 0 \\?) _gmode#
 _gmode~ 0 eq {{invalid-measure} _ffail} when} '_gmeasureid' ><
{One sorted measure per immutable checkpoint sidecar. The header binds
 row IDs to a transaction and the exact snapshot bytes by CRC.} //
{_fwide~ 1 ne {{use-flatdbnew} _ffail} when
 _dbtxn~ 0 eq {{no-checkpoint} _ffail} when
 _fgood {_dbedited~ 0 ne {{uncommitted-edits} _ffail} when} when
 _fgood {_dbtxn~ le32 _gtx@ _fn~ le16 _grows@ {~_fbase~} crc32 le32 _gbasecrc@
 {4647454d01~_gtx~~_grows~~_gbasecrc~} _ghead@} when} '_gcheckpoint' ><
{_gorder n~ _gid \\[l] _granks _gid~ _grank \\[l]
 _gid~ le16 _growid@ _grank~ 65536 mod _gsize# _gsize~ le16 _gsizehex@
 _grank~ _gsize~ sub 65536 div le32 _gscorehex@
 {~_gbody~~_growid~~_gsizehex~~_gscorehex~} _gbody@} _gpack$
{2 \\( _gmname@ _gpath@ _fstart _gmeasureid _fgood {_gcheckpoint} when
 _fgood {_gemvalid~ _gmode~ ne {_gbuild} when
 _gmode~ le8 _gwhich@ {~_ghead~~_gwhich~} _gbody@ _fn~ _gpack \\&&&
 {~_gbody~} crc32 le32 _gcrc@
 {~_gpath~} {-} {~_gcrc~~_gbody~} publishbytes {drop} {_ffail} if} when _fgood \\)} 'flatgemsave' ><
{{invalid-index} _ffail} '_gbad' ><
{-1 _granks \\l} _gblank$
{n~ 8 mul 16 add _gpos#
 {~_gbody~} _gpos~ 2 bytepart levalue _gunid#
 {~_gbody~} _gpos~ 2 add 2 bytepart levalue _gsize#
 {~_gbody~} _gpos~ 4 add 4 bytepart levalue _gscore#
 _gunid~ _fn~ ge {_gbad} when
 _gscore~ _gsize~ _gmode~ 3 lt {26} {256} if mul gt {_gbad} when
 _gscore~ _gsize~ lt {_gbad} when
 _gscore~ 65536 mul _gsize~ add _gunrank#
 _fgood {_granks _gunid~ _gseen \\[l] _gseen~ 0 ge {_gbad} when
 n~ 0 gt {_gunrank~ _gprev~ lt {_gbad} when
 _gunrank~ _gprev~ eq {_gunid~ _gprevrow~ le {_gbad} when} when} when
 _gunrank~ _granks _gunid~ \\l= _gunid~ _gorder \\l _gunrank~ _gprev# _gunid~ _gprevrow#} when} '_gunpackrow' ><
{_fgood {_gunpackrow} when} _gunpack$
{{~_gfile~} bytelen _fn~ 8 mul 20 add ne {_gbad} when
 _fgood {{~_gfile~} 4 _fn~ 8 mul 16 add bytepart _gbody@
 {~_gbody~} crc32 le32 {~_gfile~} 0 4 bytepart differ {_gbad} when} when
 _fgood {{~_gbody~} 0 15 bytepart {~_ghead~} differ {{stale-index} _ffail} when
 {~_gbody~} 15 1 bytepart levalue _gmode#
 _gmode~ 1 lt {_gbad} when _gmode~ 4 gt {_gbad} when} when
 _fgood {0 _gemvalid# _granks \\l- _gorder \\l-
 _fn~ _gblank \\&&& _fn~ _gunpack \\&&& _fgood {_gmode~ _gemvalid#} when} when} '_grestore' ><
{1 \\( _gpath@ _fstart _gcheckpoint _fgood
 {{~_gpath~} 0 0 readbytes {_gfile@ _grestore} {_ffail} if} when _fgood \\)} 'flatgemload' ><
{0 \\( _gemvalid~ \\)} 'flatgemcached' ><
{_ghi@ _glo@ _gmname@ _fstart _gresults \\l-
 _gmeasureid
 {~_glo~} le32 drop {{invalid-range} _ffail} unless
 {~_ghi~} le32 drop {{invalid-range} _ffail} unless
 _glo~ _ghi~ gt {{invalid-range} _ffail} when
 _fgood {_gemvalid~ _gmode~ ne {_gbuild} when
 _glo~ _gbound _gfirst# _ghi~ inc _gbound _gfirst~ sub _gresult \\&&&} when
 _fgood {} {_gresults \\l-} if} '_gquery' ><
{3 \\( 0 _gtext@ _gquery \\) _gresults spill _fgood} 'flatgemb' ><
{3 \\( 1 _gtext@ _gquery \\) _gresults spill _fgood} 'flatgem' ><
\\)
`,"std/flatpack.s":`{std/flatpack.s  Pack an immutable committed prefix in a separate Slang
 machine. Only the owner can publish. A worker never receives the path.} //
0 \\( _flatpack.s~ 1 \\= \\) <-?
0 \\( 1 _flatpack.s#
std/flatstage.s.
0 _bgactive#

{The message contains only hex and a constant word. Replies are data.
 Success carries four counters and a complete checksummed checkpoint.} //
{_fstart _stload
 _fgood {0 _stlive# flatdbcommit} when
 _fgood {_dbtxn~ le32 _bgt@ _dbkeep~ le32 _bgk@ _dbsaving~ le32 _bgs@ _dbhits~ le32 _bgh@
 _stseq~ {~_fbase~} _stheader _bgcheckpoint@
 {00~_bgt~~_bgk~~_bgs~~_bgh~~_bgcheckpoint~} out@}
 {flaterror asbytes _bgwhy@ {01~_bgwhy~} out@} if} '_bgwork' ><

{0 \\( _bgactive~ \\)} 'flatpackbusy' ><
{_bgid~ \\-t 0 _bgactive# {} _bgprefix@ {} _bgreply@ {} _bgpath@} '_bgstop' ><
{0 \\( _fstart _bgactive~ 1 eq {_bgstop} when _fgood \\)} 'flatpackcancel' ><
{0 \\( _stwritable _fgood {_bgactive~ 1 eq {{pack-in-progress} _ffail} when} when
 _fgood {_stseq~ _stwater~ gt
 {{~_stbase~} _bgprefix@ {~_stpath~} _bgpath@ _stseq~ _bgseq#
 {std/flatpack.s} \\t threads~ _bgid#
 {~_bgprefix~ _bgwork} _bgid~ \\<t 1 _bgactive#} when} when _fgood \\)} 'flatpackstart' ><

{{pack-conflict} _ffail} '_bgconflict' ><
{_stwritable _fgood {{~_bgpath~} {~_stpath~} differ {_bgconflict} when
 _stseq~ _bgseq~ lt {_bgconflict} when
 {~_bgprefix~} bytelen _bgcut#
 {~_bgprefix~} {~_stbase~} commonbytes _bgcut~ ne {_bgconflict} when} when} '_bgcheck' ><
{_bgcheck _fgood
 {{~_stbase~} bytelen _bgcut~ sub _bgtail#
 _bgtail~ _bgsize~ add 17 sub 16777216 gt {{file-too-large} _ffail} when
 _fgood {{~_bgreply~} 17 _bgsize~ 17 sub bytepart _bgroot@
 _bgtail~ 0 gt
 {{~_stbase~} _bgcut~ _bgtail~ bytepart _bgsuffix@ {~_bgroot~~_bgsuffix~}}
 {{~_bgroot~}} if _streplace} when
 _fgood {{~_bgreply~} 41 _bgsize~ 41 sub bytepart _fbase@ _bgseq~ _stwater# _bgtail~ _stlog#
 {~_bgreply~} 1 4 bytepart levalue _dbtxn#
 {~_bgreply~} 5 4 bytepart levalue _dbkeep#
 {~_bgreply~} 9 4 bytepart levalue _dbsaving#
 {~_bgreply~} 13 4 bytepart levalue _dbhits#
 0 _dbwrites# 0 _dbfast# 0 _findex#
 _stseq~ _bgseq~ eq {_stcount~ 0 eq} when {0 _dbedited#} {1 _dbedited#} if} when
 {} _bgroot@ {} _bgsuffix@ {} _stnew@} when} '_bgpublish' ><
{{invalid-pack-result} _ffail} '_bgbad' ><
{{~_bgreply~} bytelen _bglen@
 {{~_bglen~} 0 add _bgsize#
 _bgsize~ 1 lt {_bgbad}
 {{~_bgreply~} 0 1 bytepart _bgtag@
 {~_bgtag~} 01 same
 {{~_bgreply~} 1 _bgsize~ dec bytepart astext _ffail}
 {{~_bgtag~} 00 same {_bgsize~ 24617 ge} when {_bgsize~ 540713 le} when
 {_bgsize~ 41 sub 4096 mod 0 eq} when
 {{~_bgreply~} 17 8 bytepart 464c415453544731 same} when
 {{~_bgreply~} 25 4 bytepart levalue _bgsize~ 37 sub eq} when
 {{~_bgreply~} 37 4 bytepart levalue _bgseq~ eq} when
 {_bgpublish} {_bgbad} if} if} if}
 {_bgbad} if} '_bgfinish' ><
{_bgwait# _fstart _bgactive~ 1 eq
 {_bgid~ _bgwait~ _bgreply \\t_read
 {_bgfinish _bgstop}
 {{~_bgreply~} {worker-busy} differ {{~_bgreply~} _ffail _bgstop} when} if} when _fgood} '_bgreceive' ><
{0 \\( 0 _bgreceive \\)} 'flatpackpoll' ><
{0 \\( 1 _bgreceive \\)} 'flatpackwait' ><

{Cooperative scheduling. Run at most one publication or launch per tick.
 A fresh commit restarts the idle clock even if a worker is in flight.} //
{_stseq~ _stwater~ sub {~_bgbatches~} ge
 {yes} {_stlog~ {~_bgbudget~} ge {yes} {_bgtime~ _stchanged~ sub {~_bgidle~} ge} if} if} '_bgdue' ><
{{invalid-pack-policy} _ffail} '_bgpolicyerror' ><
{le32 {drop} {drop _bgpolicyerror} if} '_bgunsigned' ><
{_bgbudget@ _bgbatches@ _bgidle@ _fstart
 {~_bgidle~} _bgunsigned {~_bgbatches~} _bgunsigned {~_bgbudget~} _bgunsigned
 _fgood {{~_bgbatches~} 1 lt {_bgpolicyerror} when
 {~_bgbudget~} 1 lt {_bgpolicyerror} when} when
 _fgood {_bgactive~ 1 eq {0 _bgreceive}
 {_stwritable _fgood {_stseq~ _stwater~ gt
 {monoms _bgtime# _bgdue {flatpackstart} when} when} when} if} when _fgood} '_bgstep' ><
{3 \\( _bgstep \\)} 'flatpackstep' ><
{0 \\( 300 256 1048576 _bgstep \\)} 'flatpacktick' ><
\\)
`,"std/flatread.s":`{std/flatread.s  Direct committed reads. No installation into the working lists.
 Validate the selected path against its commit list. A complete audit still
 requires flatdbopen.} //
0 \\( _flatread.s~ 1 \\= \\) <-?
0 \\( 1 _flatread.s#
std/flatsdb.s.
{4096 mul _praddr# _prreads; {~_prpath~} _praddr~ 4096 readbytes
 {} {drop _dbbad {}} if} '_prraw' ><
{_prbuf@ {~_prbuf~} 4 4092 bytepart crc32 {~_prbuf~} 0 4 bytepart levalue eq} '_prcrc' ><
{_prid# _prid~ _prbase~ sub 2 sub _prdelta#
 _prdelta~ 0 lt {_dbbad} when _prdelta~ _prspan~ ge {_dbbad} when
 _prdelta~ 2 mod 0 ne {_dbbad} when
 _fgood {_prid~ _shactive~ 1 eq {_shresolve} when _prphys# _prphys~ _prraw _prcrc {_prphys~ _dbid _prexpect@
 {~_prbuf~} 0 4 bytepart _prsum@
 {~_prchecks~} _prdelta~ 6 mul 36 add 12 bytepart {~_prexpect~~_prsum~} differ {_dbbad} when}
 {_dbbad} if {~_prbuf~}} {{}} if} '_prpage' ><
{_proffset~ 4080 mod _prin#
 _proffset~ _prin~ sub 4080 div 2 mul 2 add _prbase~ add _prchunk#
 _prchunk~ _prcached~ ne {_prchunk~ _prpage _prcache@ _prchunk~ _prcached#
 {~_prcache~} 4 1 bytepart 05 differ {_dbbad} when} when
 4080 _prin~ sub _prleft~ min _prtake#
 {~_prcache~} 16 _prin~ add _prtake~ bytepart _prbytes@
 {~_prrange~~_prbytes~} _prrange@ _proffset~ _prtake~ add _proffset#
 _prleft~ _prtake~ sub _prleft#} '_prpart' ><
{_aroff~ _proffset# _arlenpart~ _prleft# {} _prrange@
 {_fgood {_prleft~ 0 gt} when} {_prpart} while {~_prrange~}} '_prslice' ><

{The commit list binds each physical page to this transaction.} //
{{~_prmeta~} 40 4 bytepart levalue dec _prlist#
 _shactive~ 1 eq {0 _prbase# _prlist~ 3 sub _prspan# _prslot~ 2 add _prlist#}
 {_prslot~ _prbase# _prlist~ _prslot~ sub 2 sub _prspan#} if
 _prspan~ 2 lt {_dbbad} when _prspan~ 128 gt {_dbbad} when
 _prspan~ 2 mod 0 ne {_dbbad} when
 {~_prmeta~} 200 8 bytepart _prlist~ _dbid differ {_dbbad} when
 _fgood {_prlist~ _prraw _prcrc
 {{~_prbuf~} _prchecks@ {~_prbuf~} _shlist@ _prtx~ _dbid _prtid@ _prspan~ 2 div le32 _prcnt@
 {~_prchecks~} 4 32 bytepart {08} 20 padbytes _prhead@
 {~_prhead~~_prtid~~_prcnt~} differ {_dbbad} when} {_dbbad} if} when} '_prcommit' ><
{_prpos# {~_fraw~} _prdir~ _prpos~ 2 mul add 2 bytepart levalue 16 add _fc#
 _fc~ _prstart~ lt {_dbbad} when
 _fvar _prsuffix# _shactive~ 1 eq {_prbranch~ 0 eq} when {_prsuffix~ 1024 gt} when
 {_prsuffix~ _shdecodekey}
 {_prsuffix~ _prplen~ add 1000 gt {_dbbad} when
 _prsuffix~ _ftake _prtail@ {~_prprefix~~_prtail~}} if {~_prkey~} byteorder _prcmp#} '_prkeyat' ><
{_prlo~ _prhi~ add _prsumidx# _prsumidx~ _prsumidx~ 2 mod sub 2 div _prmid#
 _prmid~ _prkeyat _prcmp~ 0 gt {_prmid~ _prhi#} {_prmid~ inc _prlo#} if} '_prprobe' ><
{_prnode~ _prpage _fraw@ _prphys~ _prleafphys# _prnode~ _prleafid#
 {~_fraw~} 4 1 bytepart _prkind@ 0 _prbranch#
 {~_prkind~} 0b same {1 _prbranch#} {{~_prkind~} 0a differ {_dbbad} when} if
 16 _fc# 1 _ftake levalue _prplen# 2 _ftake levalue _prhi#
 _prbranch~ 1 eq {4 _ftake levalue _prchild# 4 _ftake levalue 0 ne {_dbbad} when} when
 _prplen~ _ftake _prprefix@ _fc~ _prdir# _prdir~ _prhi~ 2 mul add _prstart#
 _prstart~ 4096 gt {_dbbad} when 0 _prlo#
 {_fgood {_prlo~ _prhi~ lt} when} {_prprobe} while
 _fgood {_prlo~ 0 gt {_prlo~ dec _prkeyat} when
 _prbranch~ 1 eq
 {_prlo~ 0 gt {4 _ftake levalue _prchild# 4 _ftake levalue 0 ne {_dbbad} when} when
 _prchild~ _prnode~ ge {_dbbad} when _prchild~ _prnode#}
 {0 _prnode# _prlo~ 0 gt {_prcmp~ 0 eq} when
 {_fvar _ftype# _ftype~ 0 eq {_dbbad} when _fgood {_dbrecord} when}
 {{missing} _ffail} if} if} when} '_prstep' ><
{_dbwhich# _dbwhich~ _prraw _prcrc
 {{~_prbuf~} _dbm@ _dbprofile} {0} if} '_prversion' ><
{0 _prversion _preven# {~_prbuf~} _prfirst@ 1 _prversion _prodd# {~_prfirst~~_prbuf~} _prguard@
 _preven~ 2 mod 0 ne {0 _preven#} when _prodd~ 2 mod 1 ne {0 _prodd#} when
 _preven~ _prodd~ max _prtx# _prtx~ 0 eq {_dbbad} when
 _fgood {_prtx~ 2 mod _prslot# _prslot~ 0 eq {{~_prfirst~}} {{~_prbuf~}} if _prmeta@
 {~_prmeta~} 32 8 bytepart _prtx~ _dbid differ {_dbbad} when
 {~_prmeta~} 64 4 bytepart levalue _prnode# _prnode~ 0 eq {_dbbad} when
 {~_prmeta~} 48 4 bytepart levalue _arlen# 0 _arpack# _arlen~ 0 gt {1 _arpack#} when
 0 _shactive# {~_prmeta~} 24 1 bytepart 03 same {1 _shactive#} when
 0 _arsq# {~_prmeta~} 24 1 bytepart 02 same {_shactive~ 1 eq} unless {1 _arsq#} when
 0 _arx# {~_prmeta~} 23 1 bytepart 58 same {1 _arx#} when
 0 _arlogical# 0 _prcached# _prcommit} when
 {_fgood {_prnode~ 0 gt} when} {_prstep} while
 _fgood {_prslot~ _prraw {~_prmeta~} differ {{file-changed} _ffail} when} when} '_prlookup' ><
{2 \\( _prkey@ _prpath@ _fstart 0 _prreads# 0 _prtx#
 {~_prkey~} bytelen _prlen@ {{~_prlen~} 1000 gt {{key-too-long} _ffail} when}
 {{invalid-key} _ffail} if
 _fgood {1 _practive# _prlookup 0 _practive#} when
 _fgood {{~_fv~}} {{}} if _fgood \\)} 'flatpeekb' ><
{2 \\( asbytes flatpeekb {astext {} {drop {} {invalid-utf8} _ffail} if} when _fgood \\)} 'flatpeek' ><
{0 \\( _prreads~ \\)} 'flatpeekreads' ><
{0 \\( _prtx~ \\)} 'flatpeektxn' ><
\\)
`,"std/flats.s":`{std/flats.s  Ordered byte pairs. One active workspace.
 All data stays in lists or byte strings. No keys are executed as names.} //
0 \\( _flats.s~ 1 \\= \\) <-?
0 \\( 1 _flats.s#
std/bytes.s.
std/line.s.

{0 \\( 1 _fok# {} _ferr@ \\)} '_fstart' ><
{_ferr@ 0 _fok#} '_ffail' ><
{_fok~ 1 eq} '_fgood' ><
{{~_ferr~}} 'flaterror' ><
{An attached staging session records only successful workspace edits.} //
0 _stlive# 0 _stremain#
{0 _stlive# 0 _stremain# 0 _stpending# 0 _stcount# _stops \\l- {} _stbase@} '_stdetach' ><
{0 \\( _stdetach _fkeys \\l- _fvalues \\l- 0 _fn# 0 _dbfast# 0 _findex# 1 _dbedited# 0 _gemvalid# 0 _fcursor# \\)} '_fclear' ><
{0 \\( _fn~ \\)} 'flatcount' ><
{0 \\( _fstart _fclear 0 _fwide# 0 _freading# {} _fpath@ {} _fbase@ _fgood \\)} 'flatnew' ><

{Lower bound on the sorted keys. The multi-page workspace supports up to 4095 entries.} //
{_flo~ _fhi~ add 2 mod _fr#
 _flo~ _fhi~ add _fr~ sub 2 div _fm#} '_fmid' ><
{_fmid
 _fkeys _fm~ _fprobe \\[l]
 {~_fprobe~} {~_fkey~} byteorder 0 lt {_fm~ inc _flo#} {_fm~ _fhi#} if} '_fhalf' ><
{_flo~ _fhi~ lt {_fhalf} when} _fstep$
{Upper bound on branch separators. Equality goes to the right child.} //
{_flo~ _fhi~ lt {_fmid _dbsep _fm~ _fprobe \\[l]
 {~_fprobe~} {~_fkey~} byteorder 0 gt {_fm~ _fhi#} {_fm~ inc _flo#} if} when} _fchild$
{_dbleaves~ dec _fhi# 6 _fchild \\&&& _flo~ _fleaf#
 _dbends _flo~ _fupper \\[l] _fupper~ _fhi#
 _flo~ 0 gt {_dbends _flo~ dec _flower \\[l] _flower~ _flo#} when} '_froute' ><
{0 _fleaf# 0 _flo# _fn~ _fhi# _findex~ 1 eq {_froute} when 12 _fstep \\&&& 0 _ffound#
 _flo~ _fn~ lt {_fkeys _flo~ _fprobe \\[l] {~_fprobe~} {~_fkey~} same {1 _ffound#} when} when} '_ffind' ><
{_fkey@ {~_fkey~} bytelen _fkl@ {{~_fkl~} 1000 gt {{key-too-long} _ffail}
 {{~_fkey~} 0 {~_fkl~} bytepart _fkey@ _ffind} if} {{invalid-key} _ffail} if} '_fseek' ><
{_fvalues _flo~ _fanswer \\[l] {~_fanswer~}} '_fvalue' ><
{1 \\( _fstart _fseek _fgood {_ffound~ 1 eq {_fvalue} {{missing} _ffail {}} if} {{}} if _fgood \\)} 'flatgetb' ><
{1 \\( asbytes flatgetb {astext { } {drop {invalid-utf8} _ffail {}} if} when _fgood \\)} 'flatget' ><
{_fkeys _ffrom~ _fk \\[l] _fvalues _ffrom~ _fv \\[l]
 {~_fk~} _fkeys _fto~ \\l= {~_fv~} _fvalues _fto~ \\l=} '_fshift' ><
{_fn~ n~ sub _fto# _fto~ dec _ffrom# _fshift} _fright$
{{} _fkeys \\l {} _fvalues \\l _fn~ _flo~ sub _fright \\&&& _fn;} '_finsert' ><
{_ffound~ 0 eq {{~_fkey~} _fkeys _flo~ \\l=} when {~_fval~} _fvalues _flo~ \\l=} '_fset' ><
{Equal-width replacements preserve every split. Keep the encoded
 inline row current and invalidate only its containing leaf.} //
{_fvalues _flo~ _foldval \\[l]
 {~_foldval~} bytelen {~_fvl~} eq
 {{~_fvl~} inc 2 mul var14 _fnewtag@
  {~_fnewtag~00~_fval~} _dbvals _flo~ \\l= 1 _dbdirty _fleaf~ \\l=}
 {0 _dbfast#} if} '_fdirty' ><
{_ffound~ 0 eq {_fn~ _fwide~ 3076 mul 1019 add ge {{page-full} _ffail} {0 _dbfast# _finsert} if} when
 _fgood {_dbfast~ 1 eq {_fdirty} when _dbfast~ 0 eq {0 _findex#} when 1 _dbedited# 0 _gemvalid# 0 _fcursor# _fset _stlive~ 1 eq {_stput} when} when} '_fupsert' ><
{_stlive~ 1 eq {_stremain~ 0 gt {{replay-pending} _ffail} when} when} '_stready' ><
{2 \\( _fstart _fval@ _fseek _stready _fgood
 {{~_fval~} bytelen _fvl@ {{~_fvl~} _fwide~ 64535 mul 1000 add gt {{value-too-long} _ffail}
 {{~_fval~} 0 {~_fvl~} bytepart _fval@ _fupsert} if} {{invalid-value} _ffail} if} when _fgood \\)} 'flatputb' ><
{2 \\( asbytes swap asbytes swap flatputb \\)} 'flatput' ><
{_flo~ n~ add _fto# _fto~ inc _ffrom# _fshift} _fleft$
{0 _dbfast# 0 _findex# 1 _dbedited# 0 _gemvalid# 0 _fcursor# _fn: _fn~ _flo~ sub _fleft \\&&& _fkeys \\-l _fvalues \\-l} '_fremove' ><
{1 \\( _fstart _fseek _stready _fgood {_ffound~ 1 eq {_fremove _stlive~ 1 eq {_stdel} when} {{missing} _ffail} if} when _fgood \\)} 'flatdelb' ><
{1 \\( asbytes flatdelb \\)} 'flatdel' ><
{_ftext~ 1 eq
 {{~_fk~} astext {_fmatch \\l} {drop {invalid-utf8} _ffail 0 _fmore#} if}
 {{~_fk~} _fmatch \\l} if} '_femitkey' ><
{_fmore~ 1 eq {_flo~ n~ add _fi# _fkeys _fi~ _fk \\[l]
 {~_fk~} {~_fkey~} commonbytes {~_fkl~} eq
 {_femitkey} {0 _fmore#} if} when} _fprefix$
{_fstart _fseek _fmatch \\l- 1 _fmore#
 _fgood {_fn~ _flo~ sub _fprefix \\&&&} when
 _fgood {} {_fmatch \\l-} if} '_fscan' ><
{1 \\( 0 _ftext@ _fscan \\) _fmatch spill _fgood} 'flatkeysb' ><
{1 \\( 1 _ftext@ asbytes _fscan \\) _fmatch spill _fgood} 'flatkeys' ><
{Half-open cursor. Any edit invalidates the current position.} //
{_fendkey@ _fstart _fseek 0 _fcursor#
 _fgood {_flo~ _fpos# {~_fendkey~} _fseek
 _fgood {_flo~ _fstop# 1 _fcursor#} when} when _fgood} '_frange' ><
{2 \\( _frange \\)} 'flatrangeb' ><
{2 \\( asbytes swap asbytes swap _frange \\)} 'flatrange' ><
{_fstart _fcursor~ 1 eq
 {_fpos~ _fstop~ lt {_fkeys _fpos~ _fk \\[l] _fvalues _fpos~ _fv \\[l]
  _fpos; {~_fk~} {~_fv~}} {{end} _ffail {} {}} if}
 {{cursor-invalid} _ffail {} {}} if _fgood} '_fnextpair' ><
{0 \\( _fnextpair \\)} 'flatnextb' ><
{astext {} {drop {invalid-utf8} _ffail {}} if} '_futf' ><
{0 \\( _fnextpair {_futf swap _futf swap _fgood {} {drop drop {} {}} if} when _fgood \\)} 'flatnext' ><

{FLATSDB2 kind 10. Payload offsets are relative to the prefix length byte.
 Entries are canonical varints, key suffixes and inline byte values.} //
{_fkeys 0 _ffirst \\[l] _fkeys -1 _flast \\[l]
 {~_ffirst~} {~_flast~} commonbytes 255 min _fp#
 {~_ffirst~} 0 _fp~ bytepart _fpre@} '_fshared' ><
{_fkeys n~ _fk \\[l] _fvalues n~ _fv \\[l]
 {~_fk~} bytelen _fp~ sub _fks#
 {~_fk~} _fp~ _fks~ bytepart _fsuf@
 _fks~ var14 _fksize@ {~_fv~} bytelen 2 mul var14 _ftag@
 {~_fksize~~_fsuf~~_ftag~~_fv~} _fentry@
 _foff~ le16 _fslot@ {~_fslots~~_fslot~} _fslots@
 {~_fentry~} bytelen _foff~ add _foff#
 _foff~ 4080 gt {{page-full} _ffail} {{~_fbody~~_fentry~} _fbody@} if} '_fpack' ><
{_fgood {_fpack} when} _fpackone$
{_fp~ le8 _fplen@ _fn~ le16 _fnumhex@
 {0a0000000000000000000000~_fplen~~_fnumhex~~_fpre~~_fslots~~_fbody~} 4092 padbytes _fbytes@
 {~_fbytes~} crc32 le32 _fcrc@ {~_fcrc~~_fbytes~}} '_fseal' ><
{0 \\( _fstart 0 _fp# {} _fpre@ _fn~ 1 gt {_fshared} when
 _fn~ 2 mul _fp~ add 3 add _foff# {} _fslots@ {} _fbody@
 _fwide~ 1 eq {{use-flatdbcommit} _ffail} when _fgood {_fn~ _fpackone \\&&&} when _fgood {_fseal} {{}} if _fgood \\)} 'flatpage' ><

{Validate into scratch lists. Never install a partial page.} //
{{invalid-leaf} _ffail} '_fcorrupt' ><
{_fwidth# {~_fraw~} _fc~ _fwidth~ bytepart _ftmp@
 {_fc~ _fwidth~ add _fc# {~_ftmp~}} {_fcorrupt {}} if} '_ftake' ><
{1 _ftake _fone@ {~_fone~} levalue 128 ge
 {1 _ftake _ftwo@ {~_fone~~_ftwo~}} {{~_fone~}} if unvar14
 {} {drop _fcorrupt 0} if} '_fvar' ><
{_fvar _fks# _freading~ 1 eq {_shactive~ 1 eq} when {_fks~ 1024 gt} when
 {_fks~ _shdecodekey _fk@}
 {_fks~ _fp~ add 1000 gt {_fcorrupt} when
 _fks~ _ftake _fsuf@ {~_fpre~~_fsuf~} _fk@} if
 _fvar _ftype# _freading~ 1 eq {_dbrecord} { _ftype~ 2 mod 0 ne {_fcorrupt} when
 _ftype~ 2000 gt {_fcorrupt} when
 _ftype~ 2 div _ftake _fv@} if
 n~ 0 gt {{~_fprev~} {~_fk~} byteorder -1 ne {_fcorrupt} when} when
 {~_fk~} _fprev@ {~_fk~} _fnewk \\l {~_fv~} _fnewv \\l} '_funpack' ><
{_fgood {{~_fraw~} n~ 2 mul _fdir~ add 2 bytepart levalue _fc~ 16 sub eq
 {_funpack} {_fcorrupt} if} when} _funpackone$
{_fnewk n~ _fk \\[l] _fnewv n~ _fv \\[l]
 {~_fk~} _fkeys \\l {~_fv~} _fvalues \\l} _finstall$
{16 _fc# 1 _ftake levalue _fp# 2 _ftake levalue _fnum#
 _fp~ _ftake _fpre@ _fc~ _fdir# _fc~ _fnum~ 2 mul add _fc#
 _fc~ 4096 gt {_fcorrupt} when
 _fnum~ 1019 gt {_fcorrupt} when
 _fnum~ 2 lt {_fp~ 0 ne {_fcorrupt} when} when
 _fgood {_fnum~ _funpackone \\&&&} when
 _fgood {{~_fraw~} 0 _fc~ bytepart 4096 padbytes {~_fraw~} differ {_fcorrupt} when} when} '_fparse' ><
{{~_fraw~} 0 4096 bytepart _fraw@
 {~_fraw~} 4 12 bytepart {0a0000000000000000000000} differ {_fcorrupt} when
 {~_fraw~} 4 4092 bytepart crc32 {~_fraw~} 0 4 bytepart levalue ne {{bad-crc} _ffail} when
 _fgood {_fparse} when} '_fcheck' ><
{_fraw@ _fstart 0 _freading# _fnewk \\l- _fnewv \\l-
 {~_fraw~} bytelen 4096 eq {_fcheck} {_fcorrupt} if
 _fgood {_fclear 0 _fwide# _fnum~ _fn# _fn~ _finstall \\&&&} when
 _fnewk \\l- _fnewv \\l- _fgood} '_fload' ><
{1 \\( _fload {{} _fpath@ {~_fraw~} _fbase@} when _fgood \\)} 'flatload' ><

{The working set is the transaction. Opening or committing a page
 establishes a rollback point. A failed commit retains all changes.} //
{_fnext@ {~_fwhere~} {~_fexpected~} {~_fnext~} publishbytes
 {drop {~_fwhere~} _fpath@ {~_fnext~} _fbase@} {_ffail} if} '_fwrite' ><
{1 \\( _fwhere@ {-} _fexpected@ flatpage {_fwrite} {drop} if _fgood \\)} 'flatcreate' ><
{1 \\( _fwhere@ _fstart {~_fwhere~} 0 0 readbytes
 {_fload {{~_fwhere~} _fpath@ {~_fraw~} _fbase@} when} {_ffail} if _fgood \\)} 'flatopen' ><
{0 \\( {~_fpath~} _fwhere@ {~_fbase~} _fexpected@ flatpage
 {{~_fpath~} {} same {_fbase@} {_fwrite} if} {drop} if _fgood \\)} 'flatcommit' ><
{0 \\( _fwide~ 1 eq {{use-flatdbrollback} _ffail} {{~_fbase~} {} same {_fclear _fstart} {{~_fbase~} _fload} if} if _fgood \\)} 'flatrollback' ><
flatnew
\\)
`,"std/flatsdb.s":`{std/flatsdb.s  FLATSDB2 v11, KEYS, ARENA and REFS trees.
 Each slot owns alternate page IDs so a commit never reuses pages
 still referenced by the preceding transaction.} //
0 \\( _flatsdb.s~ 1 \\= \\) <-?
0 \\( 1 _flatsdb.s#
std/flats.s.
{le32 _dblow@ {~_dblow~00000000}} '_dbid' ><
{_dbkind@ _dbpayload@
 {~_dbkind~0000000000000000000000~_dbpayload~} 4092 padbytes _dbbytes@
 {~_dbbytes~} crc32 le32 _dbcrc@ {~_dbcrc~~_dbbytes~}} '_dbseal' ><
{{database-full} _ffail} '_dbfull' ><
{_dbout \\l- 0 _dbcount# {} _dbchecks@ _dbslot~ 2 add _dbpg#} '_dbinit' ><
{Shared format. Logical pages 2,4,... map to physical pairs 4/5,6/7,...
 Commit lists live at 2 and 3. A generation selects one copy per pair.} //
{_shlogical# {~_shlist~} _shlogical~ 2 sub 6 mul 36 add 8 bytepart _shentry@
 {~_shentry~} 0 4 bytepart levalue _shphys#
 _shphys~ _shlogical~ 2 add lt {_dbbad} when
 _shphys~ _shlogical~ 3 add gt {_dbbad} when
 {~_shentry~} _shphys~ _dbid differ {_dbbad} when _shphys~} '_shresolve' ><
{_dbpg~ 2 add _shdest#
 _dbcount~ _sholdcount~ lt
 {_dbpg~ _shresolve _shdest#
 {~_fbase~} _shdest~ 4096 mul 4096 bytepart {~_shimage~} same
 {_dbreused;} {_shdest~ 2 mod 0 eq {_shdest;} {_shdest:} if} if} when
 _shdest~} '_shchoose' ><
{_shactive~ 1 eq
 {_shimage@ {~_shimage~} _dbout \\l
 _shloading~ 1 eq {_dbpg~ _shresolve} {_shchoose} if}
 {_dbout \\l _dbpg~} if _dbid _dbpid@
 {~_dbchecks~~_dbpid~~_dbcrc~} _dbchecks@
 _dbcount; _dbpg~ 2 add _dbpg# _dbcount~ 64 gt {_dbfull} when} '_dbemit' ><

{Overflow chains hold literal record bytes including tag zero.} //
{_dbremain~ 4072 min _dbtake#
 _dbremain~ _dbtake~ sub _dbremain#
 _dbremain~ 0 gt {_dbpg~ 2 add} {0} if _dbid _dblink@
 {~_dbrec~} _dboff~ _dbtake~ bytepart _dbchunk@
 {~_dblink~~_dbchunk~} 04 _dbseal _dbemit
 _dboff~ _dbtake~ add _dboff#} '_dbchunkwrite' ><
{0 _dbsimple# _dbpg~ _dbid _dbhead@ _dbsize~ _dbid _dblength@
 0 _dboff# _dbsize~ _dbremain#
 {_dbremain~ 0 gt} {_dbchunkwrite} while
 {01~_dblength~~_dbhead~}} '_dbspill' ><
{{} _dbrec@ _arlen~ 0 gt {_arrows n~ _dbrec \\[l]} when
 {~_dbrec~} {} same {_fnewv n~ _dbv \\[l] {00~_dbv~} _dbrec@} when
 {~_dbrec~} bytelen _dbsize#
 _dbsize~ 1000 gt {_dbspill}
 {_dbsize~ 2 mul var14 _dbtag@ {~_dbtag~~_dbrec~}} if _dbvals \\l} '_dbencode' ><
{_fgood {_dbencode} when} _dbencodeone$

{Use an uncompressed upper bound for splits. Compress each finished
 leaf and its parent separately. Separators are right-child minima.} //
{{~_dbkeylist~}} '_dbkeys' ><
{{~_dbvallist~}} '_dbvalues' ><
{_dbkeys _dbfirst~ _dblo \\[l] _dbkeys _dbend~ dec _dbhi \\[l]
 {~_dblo~} {~_dbhi~} commonbytes 255 min _dbprefix#
 {~_dblo~} 0 _dbprefix~ bytepart _dbpre@} '_dbcommon' ><
{_dbfirst~ n~ add _dbj#
 _dbkeys _dbj~ _dbk \\[l] _dbvalues _dbj~ _dbv \\[l]
 {~_dbk~} bytelen _dbprefix~ sub _dbsuffix#
 _shleaf~ 1 eq {_dbsuffix~ 32 ge} when
 {_arkeys _dbj~ _dbpart \\[l] {~_dbpart~} bytelen 1024 add var14 _dbvarwidth@}
 {_dbsuffix~ var14 _dbvarwidth@ {~_dbk~} _dbprefix~ _dbsuffix~ bytepart _dbpart@} if
 _dbpos~ le16 _dbentry@ {~_dbdir~~_dbentry~} _dbdir@
 {~_dbvarwidth~~_dbpart~~_dbv~} _dbrow@
 {~_dbbody~~_dbrow~} _dbbody@ {~_dbrow~} bytelen _dbpos~ add _dbpos#} _dbpack$
{_dbend~ _dbfirst~ sub _dbn# 0 _shleaf#
 _shactive~ 1 eq {{~_dbkeylist~} {_fnewk} same} when {1 _shleaf#} when 0 _dbprefix# {} _dbpre@
 _dbn~ 1 gt {_shleaf~ 0 eq} when {_dbcommon} when
 _dbbranch~ 1 eq {{~_dbkid0~} _dbextra@ 0b _dbtype@} {{} _dbextra@ 0a _dbtype@} if
 _dbn~ 2 mul 3 add _dbprefix~ add _dbbranch~ 8 mul add _dbpos#
 {} _dbbody@ {} _dbdir@ _dbn~ _dbpack \\&&&
 0 _dbsplit# _dbpos~ 4080 gt {1 _dbsplit# _dbbranch~ 0 eq {_dbfull} when}
 {_dbprefix~ le8 _dbplen@ _dbn~ le16 _dbnum@
 {~_dbplen~~_dbnum~~_dbextra~~_dbpre~~_dbdir~~_dbbody~} {~_dbtype~} _dbseal _dbemit} if} '_dbnode' ><
{Copy a clean leaf from the validated generation. Leaf bytes have
 no child addresses, so they can move unchanged between banks.} //
{_dbleaves~ 2 mul 2 add _dbtxn~ 2 mod add 4096 mul _dbsrc#
 {~_fbase~} _dbsrc~ 4096 bytepart _dbclean@
 {~_dbclean~} 0 4 bytepart _dbcrc@ {~_dbclean~} _dbemit _dbreused;} '_dbreuse' ><
{_dbpg~ _dbid _dbchild@
 _dbleaves~ 0 eq {{~_dbchild~} _dbkid0@ _dbpg~ _dbroot#}
 {_dbkeys _dbfirst~ _dbmin \\[l] {~_dbmin~} _dbsep \\l {~_dbchild~} _dbkids \\l} if
 _dbquick~ 1 eq {_dbdirty _dbleaves~ _dbchanged \\[l]
 _dbchanged~ 0 eq {_dbreuse} {_dbnode} if} {_dbend~ _dbends \\l _dbnode} if
 _dbleaves; _dbend~ _dbfirst# 3 _dbused#} '_dbleaf' ><
{_fnewk n~ _dbk \\[l] _dbvals n~ _dbv \\[l]
 {~_dbk~} bytelen _shcost#
 _shactive~ 1 eq {_shcost~ 32 ge} when
 {_arkeys n~ _shdesc \\[l] {~_shdesc~} bytelen _shcost#} when
 _shcost~ {~_dbv~} bytelen add 4 add _dbcost#
 _dbused~ _dbcost~ add 4080 gt {_dbleaf} when
 _dbused~ _dbcost~ add _dbused# _dbend;} '_dbfit' ><
{_fgood {_dbfit} when} _dbfitone$
{Branch levels append their separators after the leaf directory.
 First try the full prefix-compressed parent to preserve older images.
 Four children always fit with maximum length keys. Never leave a
 singleton group at the end of a level.} //
{_dbremain~ 5 eq {3} {_dbremain~ 4 min} if _dbgroup#
 _dbfirst~ _dbgroup~ add dec _dbend#
 _dbremain~ _dbwidth~ eq
 {_dbpg~ _dbid _dbnextkid@}
 {_dbsep _dbfirst~ dec _dbmin \\[l] {~_dbmin~} _dbsep \\l
  _dbkids _dbfirst~ dec _dbkid0 \\[l] _dbpg~ _dbid _dbkids \\l} if
 _dbnode _dbgroups; _dbremain~ _dbgroup~ sub _dbremain#
 _dbend~ inc _dbfirst#} '_dbgroupwrite' ><
{_dbwidth~ _dbremain# 0 _dbgroups#
 {_dbremain~ 0 gt} {_dbgroupwrite} while
 _dbbase~ _dbwidth~ add dec _dbbase# _dbgroups~ _dbwidth#
 {~_dbnextkid~} _dbkid0@} '_dbdivide' ><
{_dbbase~ _dbfirst# _dbbase~ _dbwidth~ add dec _dbend#
 _dbpg~ _dbroot# _dbnode
 _dbsplit~ 1 eq {_dbdivide} {0 _dbwidth#} if} '_dblevel' ><
{1 _dbbranch# 0 _dbbase# _dbleaves~ _dbwidth#
 {_dbsep} _dbkeylist@ {_dbkids} _dbvallist@
 {_dbwidth~ 1 gt} {_dblevel} while} '_dbparents' ><
{During v3 verification keep the stored cuts. Resizing one leaf
 need not move keys from its neighbor. Every page is still re-encoded.} //
{_fgood {_shcuts n~ _shend \\[l] _shend~ _dbend#
 _dbend~ _dbfirst~ le {_dbtotal~ 0 gt {_dbbad} when} when
 _fgood {_dbleaf} when} when} _shleafin$
{{_fnewk} _dbkeylist@ {_dbvals} _dbvallist@
 0 _dbbranch# 0 _dbfirst# 0 _dbend# 3 _dbused# 0 _dbleaves#
 0 _findex# _dbends \\l- _dbsep \\l- _dbkids \\l- _dbvals \\l-
 _dbtotal~ _dbencodeone \\&&&
 _shactive~ 1 eq {_shloading~ 1 eq} when
 {_shcuts _shnleaf \\#l _shnleaf~ 0 eq {_dbbad} when _shnleaf~ _shleafin \\&&&}
 {_fgood {_dbtotal~ _dbfitone \\&&&} when _fgood {_dbleaf} when} if
 _fgood {_dbleaves~ 1 gt {_dbparents} when} when} '_dbtree' ><

{_dbends n~ _dbboundary \\[l] _dbboundary~ _dbend# _dbleaf} _dbsameleaf$
{_fn~ _dbtotal# _dbleaves~ _dbprevious# 0 _dbleaves# 0 _dbfirst# 0 _dbbranch#
 {_fkeys} _dbkeylist@ {_dbvals} _dbvallist@ _dbsep \\l- _dbkids \\l-
 _dbprevious~ _dbsameleaf \\&&& _dbleaves~ 1 gt {_dbparents} when} '_dbrefresh' ><

{Packed profile. Group values by descending size so smaller records
 can borrow any matching range in data already stored. REFS counts every chunk touched, even on reuse.} //
{0 _arlen# 0 _arroot# 0 _arrefs# 0 _archunks# 0 _arsaved#
 0 _arsqsize# {} _arsquared@ 0 _arcubesize# {} _arcubed@ {} _arbuf@ _arrows \\l- _arcounts \\l- _arids \\l- _arpages \\l- _arhits \\l-} '_arinit' ><
{_arfrom~ n~ add _ari# _arcounts _ari~ _arc \\[l]
 _arc~ inc _arcounts _ari~ \\l=} _artouch$
{_arlenpart~ _aroutlen# 0 _arskipbyte#
 _armode~ 512 ge {_armode~ 1024 ge {3} {2} if _arpower#
 _aroff~ _arpower~ mod _arskipbyte# _aroff~ _arskipbyte~ sub _arpower~ div _aroff#
 _arlenpart~ _arskipbyte~ add _arpower~ add dec _arpair#
 _arpair~ _arpair~ _arpower~ mod sub _arpower~ div _arlenpart#} when} '_arsource' ><
{_arsize~ _arlenpart# _arsource
 _aroff~ _aroff~ 4080 mod sub 4080 div _arfrom#
 _aroff~ _arlenpart~ add dec _arlast#
 _arlast~ _arlast~ 4080 mod sub 4080 div _arfrom~ sub inc _artouch \\&&&} '_arcount' ><
{_arlen~ _aroff# _arlen~ _arsize~ add _arlen#
 _arlen~ 248880 gt {_dbfull}
 {{~_arbuf~~_arval~} _arbuf@} if} '_arappend' ><
{Index complete KiB blocks from earlier values. A CRC selects one
 candidate. Only exact byte equality permits a reference. Adjacent
 ranges coalesce before recording chunk counts.} //
{-1 _arindex \\l} _arblank$
{Modes 0 through 255 apply a constant XOR. Add 256 to reverse.
 The v11 reader understands flags 1, 2, 3. Only FLATSDBX uses 8 and 9.} //
{_armode~ 256 mod _armask#
 _armode~ 512 mod 256 ge {1} {0} if _arrev#
 _armode~ 512 ge {_arrev~ _armode~ 1024 ge {12} {10} if add le8 _artag@ _armask~ le8 _arbyte@ {~_artag~~_arbyte~}}
 {
 _armask~ 0 eq {_arrev~ 1 eq {01} {04} if}
 {_armask~ 255 eq {_arrev~ 2 add le8}
 {_arrev~ 8 add le8 _artag@ _armask~ le8 _arbyte@ {~_artag~~_arbyte~}} if} if} if} '_arflag' ><
{_aroff~ var21 _araddr@ _arsize~ var21 _arwidth@ _arflag _arflags@
 {~_arparts~~_araddr~~_arwidth~~_arflags~} _arparts@ _arn; _arcount} '_arflush' ><
{_arsize~ 0 gt {_armode~ _arnextmode~ eq
 {_armode~ 512 mod 256 lt {_aroff~ _arsize~ add _arhit~ eq {_arhit~ _arbegin~ ne} when}
 {_arhit~ _arstep~ add _aroff~ eq {_arhit~ _aroff# 1 1 eq} when} if} when
 {_arflush 0 _arsize#} unless} when
 _arsize~ 0 eq {_arhit~ _aroff# _arnextmode~ _armode#} when
 _arsize~ _arstep~ add _arsize#} '_arjoin' ><
{Normalize the first byte for the masked block index. A hit must
 still match every byte under the derived mask.} //
{_arhashbuf@ _arx~ 1 eq
 {{~_arhashbuf~} {~_arhashbuf~} 0 1 bytepart levalue viewbytes}
 {{~_arhashbuf~}} if crc32 521 mod _arbucket#} '_arhash' ><
{{~_arbuf~} _arhit~ 1 bytepart {~_artry~} 0 1 bytepart levalue viewbytes levalue
 _artrial~ add _arnextmode#} '_armasked' ><
{_artrial# _arhit~ 0 lt
 {{~_arpiece~} _artrial~ viewbytes _artry@ {~_artry~} _arhash
 _arindex _arbucket~ _arcandidate \\[l]
 _arcandidate~ 0 ge {{~_arbuf~} _arcandidate~ 1024 bytepart {~_artry~}
 _arx~ 1 eq {findxor 0 eq {_arcandidate~ _arhit# _armasked} when}
 {same {_arcandidate~ _arhit# _artrial~ _arnextmode#} when} if} when} when} '_artrialblock' ><
{0 _artrialblock _arorient~ 1 eq {256 _artrialblock
 _arx~ 0 eq {255 _artrialblock 511 _artrialblock} when} when} '_arprobe' ><
{_artrial# _arhit~ 0 lt
 {{~_arval~} _artrial~ viewbytes _artry@
 {~_arbuf~} {~_artry~} _arx~ 1 eq
 {findxor _arhit# _arhit~ 0 ge {_armasked} when}
 {findbytes _arhit# _artrial~ _arnextmode#} if} when} '_artrialfull' ><
{_arsqsize~ _arlen~ ne
 {{~_arbuf~} _arsqsize~ _arlen~ _arsqsize~ sub bytepart squarebytes _arsqadd@
 {~_arsquared~~_arsqadd~} _arsquared@ _arlen~ _arsqsize#} when} '_arexpand' ><
{_arcubesize~ _arbegin~ ne
 {{~_arbuf~} _arcubesize~ _arbegin~ _arcubesize~ sub bytepart cubebytes _arcubeadd@
 {~_arcubed~~_arcubeadd~} _arcubed@ _arbegin~ _arcubesize#} when} '_arcube' ><
{_arviewbase~ 512 eq {{~_arsquared~}} {{~_arcubed~}} if} '_arstream' ><
{_arreverse# _arhit~ 0 lt
 {{~_arneedle~} _arreverse~ viewbytes _artry@
 _arstream {~_artry~} findxor _arhit#
 _arhit~ 0 ge {_arstream _arhit~ 1 bytepart {~_artry~} 0 1 bytepart levalue viewbytes levalue
 _arreverse~ add _arviewbase~ add _arnextmode#} when} when} '_arviewprobe' ><
{_arneedle@ {~_arneedle~} bytelen _arneed#
 _arbegin~ 2 mul _arneed~ ge {512 _arviewbase# 0 _arviewprobe 256 _arviewprobe} when
 _shactive~ 1 eq {_arhit~ 0 lt} when {_arbegin~ 3 mul _arneed~ ge} when
 {_arcube 1024 _arviewbase# 0 _arviewprobe 256 _arviewprobe} when} '_arviews' ><
{0 _armode# {~_arbuf~} {~_arval~} findbytes _arhit#
 _arorient~ 1 eq {_arlen~ _arsize~ ge} when {_arhit~ 0 lt} when
 {_arx~ 1 eq {0 _artrialfull 256 _artrialfull}
 {256 _artrialfull 255 _artrialfull 511 _artrialfull} if
 _arhit~ 0 ge {_arnextmode~ _armode#} when} when
 _arsq~ 1 eq {_arhit~ 0 lt} when {_arlen~ 2 _shactive~ add mul _arsize~ ge} when
 {_arlen~ _arbegin# _arexpand {~_arval~} _arviews
 _arhit~ 0 ge {_arnextmode~ _armode#} when} when _arhit~ _aroff#} '_arsearch' ><
{_arlen~ _arhit# _arlen~ _arstep~ add _arlen#
 _arlen~ 248880 gt {_dbfull} {{~_arbuf~~_arpiece~} _arbuf@} if} '_arplace' ><
{_artotal~ _arwalk~ sub 1024 min _arstep#
 {~_arval~} _arwalk~ _arstep~ bytepart _arpiece@ 0 _arnextmode# 0 _arhit# _arhit:
 _arstep~ 1024 eq {_arprobe} when
 _arsq~ 1 eq {_arhit~ 0 lt} when {_arstep~ 256 ge} when
 {{~_arpiece~} _arviews} when
 _arhit~ 0 lt {_arplace} {_arsaved~ _arstep~ add _arsaved#} if
 _fgood {_arjoin} when _arwalk~ _arstep~ add _arwalk#} '_arblock' ><
{_arbegin~ n~ 1024 mul add _arhere#
 {~_arbuf~} _arhere~ 1024 bytepart _arhash
 _arhere~ _arindex _arbucket~ \\l=} _arregister$
{_arlen~ _arbegin~ sub _arnew#
 _arnew~ _arnew~ 1024 mod sub 1024 div _arregister \\&&&} '_arremember' ><
{_arsq~ 1 eq {_arexpand} when 0 _arsize# 0 _arwalk#
 {_fgood {_arwalk~ _artotal~ lt} when} {_arblock} while} '_arblocks' ><
{_arsearch
 _arlogical~ _arsize~ add _arlogical# _arlogical~ 4194304 gt {_dbfull} when
 _arsize~ _artotal# _arlen~ _arbegin# 0 _arn# {} _arparts@
 _aroff~ 0 lt
 {_arold~ 0 eq {_artotal~ 2048 ge} when {_arblocks} {_arappend} if}
 {_arsaved~ _arsize~ add _arsaved#} if
 _fgood {_arflush _artotal~ var21 _arwidth@ _arn~ le8 _arnumhex@
 {01~_arwidth~~_arnumhex~~_arparts~} _arrows _aritem~ \\l=
 _arold~ 0 eq {_arremember} when} when} '_arstore' ><
{_fgood {n~ _aritem# _fnewv _aritem~ _arval \\[l]
 {~_arval~} bytelen _arsize#
 _arsize~ _arlow~ ge {_arsize~ _arhigh~ lt {_arstore} when} when} when} _arvisit$
{_arhigh@ _arlow# _dbtotal~ _arvisit \\&&&} '_arclass' ><
{{} _arrows \\l} _arempty$
{0 _arcounts \\l} _arzero$
{n~ _aridx# _aridx~ 4080 mul _arstart#
 {~_arbuf~} _arstart~ _arlen~ _arstart~ sub 4080 min bytepart _archunk@
 _aridx~ le8 _arbyte@ {00000000000000~_arbyte~} _arids \\l
 _dbpg~ _dbid _arpage@ {10~_arpage~} _arpages \\l
 _arcounts _aridx~ _arc \\[l] _arc~ _dbid _arref@ {10~_arref~} _arhits \\l
 {~_archunk~} 05 _dbseal _dbemit} _archunkout$
{_arlen~ dec _arlast# _arlast~ _arlast~ 4080 mod sub 4080 div inc _archunks#
 _archunks~ _archunkout \\&&&
 {_arids} _dbkeylist@ 0 _dbbranch# 0 _dbfirst# _archunks~ _dbend#
 _dbpg~ _arroot# {_arpages} _dbvallist@ _dbnode
 _dbpg~ _arrefs# {_arhits} _dbvallist@ _dbnode} '_arwrite' ><
{Pack keys and values in logical key order. A reference always
 names immutable arena bytes, never another row or another reference.} //
{_fnewk n~ _shkey \\[l] {~_shkey~} bytelen 32 ge {32 _shmin#} when} _shclass$
{n~ _aritem# _fnewk _aritem~ _arval \\[l]
 {~_arval~} bytelen _arsize#
 _arsize~ 32 ge {_arstore _arrows _aritem~ _shrec \\[l]
 {~_shrec~} _arkeys \\l {} _arrows _aritem~ \\l=} {{} _arkeys \\l} if
 _fgood {_fnewv _aritem~ _arval \\[l] {~_arval~} bytelen _arsize#
 _arsize~ _shmin~ ge {_arstore} when} when} '_shpair' ><
{_fgood {_shpair} when} _shrow$
{_arkeys \\l- 1000 _shmin# _dbtotal~ _shclass \\&&& _dbtotal~ _shrow \\&&&} '_sharena' ><
{_arindex \\l- _arold~ 0 eq {521 _arblank \\&&&} when
 0 _arlogical# _dbtotal~ _arempty \\&&& 61 _arzero \\&&&
 _shactive~ 1 eq {_sharena} {_arsq~ 1 eq {256 65536 _arclass} {4080 65536 _arclass 1000 4080 _arclass 256 1000 _arclass} if} if
 _fgood {_arlen~ 0 gt {_arwrite} when} when} '_arplan' ><

{One commit-list page covers this bounded snapshot.} //
{_dbtx~ _dbid _dbt@ _dbcount~ le32 _dbentries@
 {0000000000000000~_dbt~~_dbentries~~_dbchecks~} 08 _dbseal _dbout \\l
 _shactive~ 1 eq {_dbtx~ 2 mod 2 add _dbid _dblist@ _dbpg~ 2 add _dbid _dbpages@}
 {_dbpg~ _dbid _dblist@ _dbpg~ inc _dbid _dbpages@} if
 _dbroot~ _dbid _dbr@ _dbtotal~ _dbid _dbitems@
 _arlen~ _dbid _arbytes@ _arroot~ _dbid _artable@ _arrefs~ _dbid _arrefsroot@
 _shactive~ 1 eq {464c41545344425803000000} {_arx~ 1 eq {_arsq~ 1 eq {464c41545344425802000000} {464c41545344425801000000} if} {464c4154534442320b000000} if} if _dbmagic@
 {~_dbmagic~00100000~_dbt~~_dbpages~~_arbytes~~_dbitems~~_dbr~~_artable~~_arrefsroot~} 152 padbytes _dbhdr@
 {~_dbhdr~0100000000000000} 184 padbytes _dbhdr@
 {~_dbhdr~~_dblist~} 01 _dbseal _dbmeta@} '_dbfinish' ><
{0 _dbfast# 0 _dbquick# 0 _dbreused# 1 _dbsimple# _dbinit _arinit _arpack~ 1 eq {_arplan} when _fgood {_dbtree} when _fgood {_dbfinish} when} '_dbbuild' ><
{_fkeys n~ _dbk \\[l] _fvalues n~ _dbv \\[l]
 {~_dbk~} _fnewk \\l {~_dbv~} _fnewv \\l} _dbcopy$
{_fnewk \\l- _fnewv \\l- _fn~ _dbtotal# _fn~ _dbcopy \\&&&} '_dbsnapshot' ><
{0 \\( flatnew 1 _fwide# 0 _dbtxn# 0 _dbkeep# 0 _dbshared# 0 _dbsq# 0 _dbx# 0 _dbpool# 0 _dbsaving# 0 _dbwrites# 0 _dbhits# _fgood \\)} 'flatdbnew' ><

{0 \\( flatdbnew 1 _dbpool# _fgood \\)} 'flatdbpacked' ><
{0 \\( flatdbpacked 1 _dbx# _fgood \\)} 'flatdbxor' ><
{0 \\( flatdbxor 1 _dbsq# _fgood \\)} 'flatdbsquare' ><
{0 \\( flatdbsquare 1 _dbshared# _fgood \\)} 'flatdbshared' ><
{0 \\( _fstart _fwide~ 1 eq {1 _dbpool#} {{use-flatdbnew} _ffail} if _fgood \\)} 'flatdbpack' ><
{0 \\( _fwide~ 1 eq {_dbsaving~} {0} if \\)} 'flatdbsaved' ><
{0 _dbdirty \\l} _dbzero$
{0 _dbedited# _shactive~ _dbshared# _arsq~ _dbsq# _arx~ _dbx# _arsaved~ _dbsaving# _arpack~ _arx~ max _dbpool#
 _dbsimple~ _dbfast# _dbpool~ 1 eq {0 _dbfast#} when
 _dbdirty \\l- _dbfast~ 1 eq {_dbleaves~ _dbzero \\&&&} when} '_ardone' ><
{0 \\( _dbwrites~ \\)} 'flatdbwritten' ><
{0 \\( _dbhits~ \\)} 'flatdbreused' ><
{Keep only the preceding snapshot and the new one. The file is
 published under the same compare-and-replace lock as a single leaf.} //
{n~ 2 lt {{~_dbmeta~}} {_dbout _dbindex~ _dbpage \\[l] _dbindex; {~_dbpage~}} if} '_dbfresh' ><
{n~ _dbkeep~ lt {{~_fbase~} n~ 4096 mul 4096 bytepart} {{} 4096 padbytes} if} '_dbold' ><
{n~ 2 mod _dbslot~ eq {_dbfresh} {_dbold} if _dbpage@
 {~_dbfile~~_dbpage~} _dbfile@} _dbmerge$
{{~_fwhere~} {~_fexpected~} {~_dbfile~} 4096 _dbslot~ patchbytes
 {_dbwritten# {~_dbfile~} _fbase@} {_ffail} if} '_dbpatch' ><
{{~_dbfile~} bytelen 4096 div _dbwritten# {~_dbfile~} _fwrite} '_dbreplace' ><
{{~_fexpected~} {-} same {_dbreplace}
 {{~_fexpected~} bytelen {~_dbfile~} bytelen eq {_dbpatch} {_dbreplace} if} if} '_dbdisk' ><
{_dbtx~ 2 mod _dbslot# {} _dbfile@ 0 _dbwritten#
 _dbpg~ 2 add _dbkeep~ max _shmerge \\&&&} '_shpublish' ><
{n~ 4 lt
 {n~ 2 mod _dbslot~ eq
 {n~ 2 lt {{~_dbmeta~}} {_dbout _dbcount~ _shpage \\[l] {~_shpage~}} if}
 {_dbold} if}
 {n~ _dbpg~ 2 add lt
 {n~ 4 sub _shn# _shn~ _shn~ 2 mod sub 2 div _shi#
 {~_dbchecks~} _shi~ 12 mul 4 bytepart levalue n~ eq
 {_dbout _shi~ _shpage \\[l] {~_shpage~}} {_dbold} if} {_dbold} if} if _shpage@
 {~_dbfile~~_shpage~} _dbfile@} _shmerge$
{_shactive~ 1 eq {_shpublish} {0 _dbindex# 0 _dbwritten# {} _dbfile@ _dbpg~ inc _dbkeep~ max _dbmerge \\&&&} if
 {~_fwhere~} {} same {{~_dbfile~} _fbase@} {_dbdisk} if
 _fgood {_dbwritten~ _dbwrites# _dbreused~ _dbhits# _dbleaves~ 1 gt {1 _findex#} when _ardone _dbtx~ _dbtxn# _dbpg~ inc _shactive~ add _dbkeep#} when} '_dbpublish' ><
{_fstart _stlive~ 1 eq {{use-flatstagecommit} _ffail} when _fwide~ 1 ne {{use-flatdbnew} _ffail} when
 _dbtxn~ 4294967295 ge {{transaction-limit} _ffail} when
 _fgood {_dbtxn~ inc _dbtx# _dbtx~ 2 mod _dbslot# _dbshared~ _shactive# 0 _shloading# 0 _sholdcount#
 _shactive~ 1 eq {0 _dbslot# _dbtxn~ 0 gt
 {{~_fbase~} _dbtxn~ 2 mod 2 add 4096 mul 4096 bytepart _shlist@
 {~_shlist~} 32 4 bytepart levalue _sholdcount#} when} when
 0 _arold# 1 _arorient# _dbsq~ _arsq# _dbx~ _arx# _dbpool~ _arpack#
 _dbfast~ 1 eq {_arpack~ 0 eq} when
 {1 _dbquick# 0 _dbreused# _dbinit _arinit _dbrefresh _dbfinish}
 {_dbsnapshot _dbbuild} if
 _fgood {_dbpublish} when} when _fgood} '_dbsave' ><
{1 \\( _fwhere@ {-} _fexpected@ {~_fwhere~} {} same {{invalid-path} _ffail} {_dbsave} if _fgood \\)} 'flatdbcreate' ><
{0 \\( {~_fpath~} _fwhere@ {~_fbase~} _fexpected@ _dbsave \\)} 'flatdbcommit' ><
{0 \\( _fwide~ 1 eq {_dbtxn~} {0} if \\)} 'flatdbtxn' ><

{Decode into scratch lists. Only install a snapshot after reproducing
 its complete page set, including separators, links and commit CRCs.} //
{{invalid-database} _ffail} '_dbbad' ><
{_dbat# _dbat~ _dbextent~ lt
 {{~_dbinput~} _dbat~ 4096 mul 4096 bytepart}
 {_dbbad {}} if} '_dbread' ><
{A valid foreign meta must never be mistaken for a torn write.
 Reject other versions, unsupported tables and wider counters.} //
{{unsupported-database} _ffail} '_dbforeign' ><
{{~_dbm~} 4 28 bytepart {010000000000000000000000464c4154534442580300000000100000} same
 {0 _dbwhich#} {{~_dbm~} 4 28 bytepart {010000000000000000000000464c4154534442320b00000000100000} differ
 {{~_dbm~} 4 28 bytepart {010000000000000000000000464c4154534442580100000000100000} differ
 {{~_dbm~} 4 28 bytepart {010000000000000000000000464c4154534442580200000000100000} differ {_dbforeign} when} when} when} if
 {~_dbm~} 36 4 bytepart {00000000} differ {_dbforeign} when
 {~_dbm~} 44 4 bytepart {00000000} differ {_dbforeign} when
 {~_dbm~} 52 4 bytepart {00000000} differ {_dbforeign} when
 {~_dbm~} 68 4 bytepart {00000000} differ {_dbforeign} when
 {~_dbm~} 48 4 bytepart levalue _arlen#
 _arlen~ 248880 gt {_dbforeign} when
 _arlen~ 0 eq {{~_dbm~} 72 16 bytepart {} 16 padbytes differ {_dbforeign} when}
 {_arlen~ dec _arlast# _arlast~ _arlast~ 4080 mod sub 4080 div inc 2 mul _dbwhich~ add 2 add _arroot#
 _arroot~ _dbid _archeck@ _arroot~ 2 add _dbid _archeck2@
 {~_dbm~} 72 16 bytepart {~_archeck~~_archeck2~} differ {_dbforeign} when} if
 {~_dbm~} 88 80 bytepart {} 80 padbytes differ {_dbforeign} when
 {~_dbm~} 168 32 bytepart {01} 32 padbytes differ {_dbforeign} when
 {~_dbm~} 204 3892 bytepart {} 3892 padbytes differ {_dbforeign} when
 {~_dbm~} 32 4 bytepart levalue} '_dbprofile' ><
{_dbwhich# _dbwhich~ _dbread _dbm@
 {~_dbm~} 4 4092 bytepart crc32 {~_dbm~} 0 4 bytepart levalue eq
 {_dbprofile} {0} if} '_dbversion' ><
{_shactive~ 1 eq {_shresolve} when _dbread} '_dbdataread' ><
{_dbcur~ _practive~ 1 eq {_prpage} {_dbdataread} if _dbover@
 {~_dbover~} 4 1 bytepart 04 differ {_dbbad} when
 {~_dbover~} 16 8 bytepart _dbrest~ 4072 gt {_dbcur~ 2 add} {0} if _dbid differ {_dbbad} when
 _dbrest~ 4072 min _dbamount#
 {~_dbover~} 24 _dbamount~ bytepart _dbpiece@
 {~_dbdata~~_dbpiece~} _dbdata@
 _dbcur~ 2 add _dbcur# _dbrest~ _dbamount~ sub _dbrest#} '_dbpiecein' ><
{4 _ftake levalue _dbrest# 4 _ftake levalue 0 ne {_dbbad} when
 4 _ftake levalue _dbcur# 4 _ftake levalue 0 ne {_dbbad} when
 _dbrest~ 1000 le {_dbbad} when _dbrest~ 65536 gt {_dbbad} when
 {} _dbdata@ {_fgood {_dbrest~ 0 gt} when} {_dbpiecein} while} '_dbfollow' ><
{Read bounded tag-1 segments. Re-encoding checks the
 declared count, length, orientation, offsets and reference tables.} //
{{~_dbdata~} _arpos~ _arfield~ add 1 bytepart levalue 128 ge
 {_arfield;} when} '_armore' ><
{0 _arfield# _armore _arfield~ 1 eq {_armore} when _arfield;
 {~_dbdata~} _arpos~ _arfield~ bytepart unvar21 _arvalnum@
 {{~_arvalnum~}} {_dbbad 0} if} '_arnum' ><
{_arnum _arreadnum@ _arpos~ _arfield~ add _arpos# {~_arreadnum~}} '_arnext' ><
{{~_dbdata~} _arpos~ 1 bytepart _arcode@ _arpos;
 {04 0 01 256 02 255 03 511 08 512 09 768 0a 1024 0b 1280 0c 1536 0d 1792} {~_arcode~} -1 \\?) _armode#
 _armode~ 0 lt {_dbbad} when
 _armode~ 512 ge {_arx~ 1 eq
 {{~_dbdata~} _arpos~ 1 bytepart levalue _arinputmask@ _arpos;
 _armode~ 1024 ge {_arsq~ 1 ne {_dbbad} when _armode~ 1536 ge {_shactive~ 1 ne {_dbbad} when} when}
 {{~_arinputmask~} 1 lt {_dbbad} when {~_arinputmask~} 254 gt {_dbbad} when} if
 _armode~ 512 sub {~_arinputmask~} add _armode#} {_dbbad} if} when
 _armode~ 0 gt {1 _arorient# 0 _arold#} when} '_arreadflag' ><
{_arnext _aroff# _arnext _arlenpart#
 _arlenpart~ 0 eq {_dbbad} when
 _arread~ _arlenpart~ add _arread# _arread~ _arsize~ gt {_dbbad} when
 _arreadflag _arsource _aroff~ _arlenpart~ add _arlen~ gt {_dbbad} when
 _fgood {_practive~ 1 eq {_prslice} {{~_arbuf~} _aroff~ _arlenpart~ bytepart} if
 _armode~ 512 ge {_arpower~ powerbytes _arskipbyte~ _aroutlen~ bytepart} when
 _armode~ 512 mod viewbytes _arpart@
 {~_fv~~_arpart~} _fv@} when} '_arreadpart' ><
{_fgood {_arreadpart} when} _arreadone$
{1 _arpos# _arnext _arsize# _arnext _arn#
 _arsize~ _shactive~ 1 eq {32} {256} if lt {_dbbad} when _arsize~ 65535 gt {_dbbad} when
 _arn~ 1 lt {_dbbad} when _arn~ 64 gt {_dbbad} when
 _arn~ 1 gt {0 _arold#} when
 _arlogical~ _arsize~ add _arlogical# _arlogical~ 4194304 gt {_dbbad} when
 _fgood {0 _arread# _arn~ _arreadone \\&&&
 _arread~ _arsize~ ne {_dbbad} when
 {~_dbdata~} bytelen _arpos~ ne {_dbbad} when} when} '_arsegment' ><
{_shwidth# _shwidth~ 1024 le {_dbbad} when _shwidth~ 1040 gt {_dbbad} when
 _fgood {_shwidth~ 1024 sub _ftake _dbdata@ {} _fv@
 {~_dbdata~} 0 1 bytepart 01 same {_arsegment} {_dbbad} if
 {~_fv~} bytelen 1000 gt {_dbbad} when {~_fv~}} {{}} if} '_shdecodekey' ><
{n~ 2 mul 2 add _dbslot~ add _dbdataread 16 4080 bytepart _archunk@
 {~_arbuf~~_archunk~} _arbuf@} _archunkin$
{1 _arold# 0 _arorient# 0 _arx# 0 _arsq# {~_dbm~} 24 1 bytepart 02 same {_shactive~ 1 eq} unless {1 _arsq#} when
 {~_dbm~} 23 1 bytepart 58 same {1 _arx# 1 _arorient# 0 _arold#} when 0 _arskip# 0 _arlogical# {} _arbuf@
 {~_dbm~} 48 4 bytepart levalue _arlen# 0 _arpack#
 _shactive~ 1 eq {1 _arpack#} when _arlen~ 0 gt {1 _arpack#
 _arlen~ dec _arlast# _arlast~ _arlast~ 4080 mod sub 4080 div inc _archunks#
 _archunks~ 2 add _arskip#
 _arskip~ _dbspan~ ge {_dbbad} when
 _fgood {_archunks~ _archunkin \\&&&} when} when} '_arload' ><
{_ftype~ 1 eq {_dbfollow}
 {_ftype~ 2 mod 0 ne {_dbbad} when _ftype~ 2000 gt {_dbbad} when
  _ftype~ 2 div _ftake _dbdata@} if
 {} _fv@ _fgood {{~_dbdata~} 0 1 bytepart {00} same
 {{~_dbdata~} 1 {~_dbdata~} bytelen dec bytepart _fv@} {_arpack~ 1 eq {_arsegment} {_dbbad} if} if} when} '_dbrecord' ><
{_dbtotal~ 0 gt {_fnewk _dbtotal~ dec _dbprev \\[l]} when
 _fcheck _fgood {_dbtotal~ _fnum~ add 4095 gt {_dbbad} when} when
 _fgood {_dbtotal~ 0 gt {_fnewk _dbtotal~ _dbg \\[l]
 {~_dbprev~} {~_dbg~} byteorder -1 ne {_dbbad} when} when
 _dbtotal~ _fnum~ add _dbtotal# _shactive~ 1 eq {_dbtotal~ _shcuts \\l} when} when} '_dbleafin' ><
{_fgood {n~ _arskip~ add 2 mul 2 add _dbslot~ add _dbdataread _fraw@
 {~_fraw~} 4 1 bytepart 0a same {_dbleafin} when} when} _dbextract$
{_fgood {_dbout n~ _dbtest \\[l]
 _shactive~ 1 eq {n~ _dbcount~ eq} when
 {{~_shlist~}} {n~ 2 mul 2 add _dbslot~ add _dbdataread} if
 {~_dbtest~} differ {_dbbad} when} when} _dbverify$
{_shcuts \\l- _fnewk \\l- _fnewv \\l- 0 _dbtotal# 1 _freading#
 _arload _fgood {_dbspan~ _arskip~ sub _dbextract \\&&&} when 0 _freading#
 _fgood {_dbbuild} when
 _fgood {{~_dbmeta~} {~_dbm~} differ {_dbbad} when} when
 _fgood {_dbcount~ inc _dbverify \\&&&} when} '_dbdecode' ><
{_fstart _dbtx~ 2 mod _dbslot# _dbslot~ _dbread _dbm@
 {~_dbm~} 40 4 bytepart levalue _dbsizein#
 _dbsizein~ _dbextent~ gt {_dbbad} when
 0 _shactive# 1 _shloading#
 {~_dbm~} 24 1 bytepart 03 same
 {1 _shactive# _dbslot~ 2 add _dbread _shlist@ 0 _dbslot# _dbsizein~ 4 sub _dbspan#}
 {_dbsizein~ _dbslot~ sub 3 sub _dbspan#} if
 _dbspan~ 2 lt {_dbbad} when _dbspan~ 128 gt {_dbbad} when
 _dbspan~ 2 mod 0 ne {_dbbad} when
 _fgood {_dbspan~ 2 div _dbspan# _dbdecode} when} '_dbtry' ><
{0 _dbversion _dbeven# 1 _dbversion _dbodd#
 _dbeven~ 2 mod 0 ne {0 _dbeven#} when
 _dbodd~ 2 mod 1 ne {0 _dbodd#} when
 _dbeven~ _dbodd~ max _dbtx#
 _fgood {_dbtx~ 0 gt {_dbtry
 _fgood {} {_dbeven~ _dbodd~ min _dbtx# _dbtx~ 0 gt {_dbtry} when} if} {_dbbad} if} when} '_dbchoose' ><
{_dbinput@ 0 _dbfast# _fstart {~_dbinput~} bytelen _dblen@
 {{~_dblen~} 4096 mod 0 ne {_dbbad} when
 {~_dblen~} 4096 div _dbextent# _dbextent~ 5 lt {_dbbad} when
 _dbextent~ 132 gt {_dbbad} when} {_dbbad} if
 _fgood {{~_dbinput~} 0 {~_dblen~} bytepart _dbinput@ _dbchoose} when _fgood {_fclear 0 _dbwrites# 0 _dbhits# 1 _fwide# _dbtotal~ _fn# _fn~ _finstall \\&&&
 _dbleaves~ 1 gt {1 _findex#} when _ardone _dbtx~ _dbtxn# _dbpg~ inc _shactive~ add _dbkeep# {~_dbinput~} _fbase@} when _fgood} '_dbload' ><
{0 \\( _fstart _fwide~ 1 eq {{~_fbase~} {} differ} when
 {{~_fbase~}} {{no-checkpoint} _ffail {}} if _fgood \\)} 'flatdbimage' ><
{1 \\( _dbload {{} _fpath@} when _fgood \\)} 'flatdbload' ><
{1 \\( _fwhere@ _fstart {~_fwhere~} 0 0 readbytes
 {_dbload {{~_fwhere~} _fpath@} when} {_ffail} if _fgood \\)} 'flatdbopen' ><
{0 \\( _stlive~ 1 eq {{use-flatstageopen} _ffail} {_fwide~ 1 eq
 {_dbtxn~ 0 eq {_dbshared~ 1 eq {flatdbshared} {_dbx~ 1 eq {_dbsq~ 1 eq {flatdbsquare} {flatdbxor} if} {_dbpool~ 1 eq {flatdbpacked} {flatdbnew} if} if} if} {{~_fbase~} _dbload} if}
 {{use-flatrollback} _ffail} if} if _fgood \\)} 'flatdbrollback' ><
\\)
`,"std/flatsearch.s":`{std/flatsearch.s  Aho-Corasick over visible workspace values.
 Each node has a byte string of labels, parallel child IDs, terminal
 pattern IDs, a failure link and the closest proper terminal suffix.} //
0 \\( _flatsearch.s~ 1 \\= \\) <-?
0 \\( 1 _flatsearch.s#
std/flatsdb.s.

{{} _aclabels \\l 0 _acfail \\l 0 _acdict \\l 0 _acbase \\l 0 _acown \\l
 {_acE~_acsize~} \\l- {_acO~_acsize~} \\l- _acsize;} '_acnode' ><
{_fcursor~ 2 eq {0 _fcursor#} when 0 _acbuilt#} '_acreset' ><
{0 \\( _acreset 0 _acsize# 0 _acpatterns# {} _acprev@ _acroute \\l- 0 _acroute \\l
 _aclens \\l-
 _aclabels \\l- _acfail \\l- _acdict \\l- _acbase \\l- _acown \\l- _acstop \\l- _acnode _fstart _fgood \\)} 'flatsearchnew' ><
flatsearchnew
{One first match per value. The prefix lower bound comes from _fseek.
 Find the end without replacing an active search or range cursor.} //
{_flo~ _fhi~ lt {_fmid _fkeys _fm~ _fprobe \\[l]
 {~_fprobe~} {~_fkey~} commonbytes {~_fkl~} eq
 {_fm~ inc _flo#} {_fm~ _fhi#} if} when} _acbound$
{_acoffsets n~ _acwhere \\[l] _acwhere~ 0 ge
 {_fkeys _acfirst~ n~ add _fk \\[l] _femitkey _acwhere~ _fmatch \\l} when} _acfound$
{_acneedle@ _fstart _fseek _fmatch \\l-
 _fgood {_flo~ _acfirst# _fn~ _fhi# 12 _acbound \\&&&
 _acxor~ 1 eq
 {_fvalues _acfirst~ _flo~ {~_acneedle~} _acoffsets \\byte_xfind_rows}
 {_fvalues _acfirst~ _flo~ {~_acneedle~} _acoffsets \\byte_find_rows} if
 {_flo~ _acfirst~ sub _acfound \\&&&} {{invalid-needle} _ffail} if} when
 _fgood {} {_fmatch \\l-} if} '_acfind' ><
{2 \\( 0 _ftext@ 0 _acxor@ _acfind \\) _fmatch spill _fgood} 'flatfindb' ><
{2 \\( 1 _ftext@ 0 _acxor@ asbytes swap asbytes swap _acfind \\) _fmatch spill _fgood} 'flatfind' ><
{2 \\( 0 _ftext@ 1 _acxor@ _acfind \\) _fmatch spill _fgood} 'flatfindxorb' ><
{2 \\( 1 _ftext@ 1 _acxor@ asbytes swap asbytes swap _acfind \\) _fmatch spill _fgood} 'flatfindxor' ><

{One offset for each row and pattern. Both output formats use the same
 prefix bounds and prepared search. A miss is -1. Empty patterns match at zero.} //
{batch.destination@ batch.patterns@ _fstart _fseek
 _fgood
 {_flo~ batch.first# _fn~ _fhi# 12 _acbound &&&
  _flo~ batch.first~ sub batch.rows#
  {~batch.patterns~} batch.columns #l
  batch.masked~ 1 eq
  {_fvalues batch.first~ _flo~ {~batch.patterns~} {~batch.destination~} byte_xfind_many_rows}
  {_fvalues batch.first~ _flo~ {~batch.patterns~} {~batch.destination~} byte_find_many_rows} if
  {{invalid-batch} _ffail} unless} when
 _fgood} 'batch.search' ><

{batch.offsets batch.index~ batch.where [l] batch.index;
 {~batch.where~} 0 ge {{~batch.key~} n~ {~batch.where~} _fmatch l} when} batch.column$
{_fkeys batch.first~ n~ add batch.key [l]
 batch.columns~ batch.column &&&} batch.row$
{0 frame _fmatch l- endframe {batch.offsets} batch.search
 {0 batch.index# batch.rows~ batch.row &&&} when} 'batch.triples' ><
{2 frame 0 batch.masked@ batch.triples endframe _fmatch spill _fgood} 'flatfindmanyb' ><
{2 frame 1 batch.masked@ batch.triples endframe _fmatch spill _fgood} 'flatfindmanyxorb' ><

{A matrix owns a snapshot of the selected keys and offsets. Keeping
 the keys beside their offsets preserves row identity across edits.} //
{0 frame matrix.keys l- matrix.offsets l-
    0 matrix.rows# 0 matrix.columns#
 endframe} 'flatmatrixclear' ><
flatmatrixclear
{_fkeys batch.first~ n~ add :key [l] {~:key~} matrix.keys l} matrix.copyKey$
{{matrix.offsets} batch.search
 {matrix.keys l-
  batch.rows~ matrix.rows# batch.columns~ matrix.columns#
  matrix.rows~ matrix.copyKey &&&} when
 _fgood} 'matrix.capture' ><
{2 frame 0 batch.masked@ matrix.capture endframe} 'flatmatrixb' ><
{2 frame 1 batch.masked@ matrix.capture endframe} 'flatmatrixxorb' ><
{0 frame matrix.rows~ endframe}    'flatrows' ><
{0 frame matrix.columns~ endframe} 'flatcolumns' ><

{1 frame matrix.row@ {~matrix.row~} le32 drop
    {{~matrix.row~} matrix.rows~ lt} when
 endframe} 'matrix.inRange' ><
{1 frame matrix.inRange
    {matrix.keys {~matrix.row~} :key [l] {~:key~} yes}
    {{outside-matrix} no} if
 endframe} 'flatrowkey' ><
{2 frame matrix.column@ matrix.inRange
    {{~matrix.column~} le32 drop} when
    {{~matrix.column~} matrix.columns~ lt} when
    {{~matrix.row~} matrix.columns~ mul {~matrix.column~} add :index#
     matrix.offsets :index~ :offset [l] {~:offset~} yes}
    {{outside-matrix} no} if
 endframe} 'flatoffset' ><

{_aclabels _acat~ _acset \\[l]
 {~_acset~} {~_acbyte~} findbytes _acslot#
 _acslot~ 0 lt {-1 _acdest#}
 {{_acE~_acat~} _acslot~ _acedge \\[l] _acedge~ 0 add _acdest#} if} '_aclookup' ><
{The route holds one node ID per depth of the previous nonempty pattern.
 Only the common prefix is valid for reuse. Node IDs survive link rebuilds.} //
{0 _acroute \\l} _acroom$
{_acsize~ {_acE~_acat~} \\l _acsize~ _acat# _acnode
 _acdepth; _acat~ _acroute _acdepth~ \\l=} _acgrow$
{{~_acpat~} _acdepth~ 1 bytepart _aclabels _acat~ \\l=
 _acgrow.} _acsuffixbyte$
{At the first missing edge only the parent has existing labels.
 All remaining nodes are new and need no searches.} //
{{~_acset~~_acbyte~} _aclabels _acat~ \\l= _acgrow.
 {~_acwidth~} _acdepth~ sub _acsuffixbyte \\&&&} _acbranch$
{_acdepth~ {~_acwidth~} \\== <-? //
 {~_acpat~} _acdepth~ 1 bytepart _acbyte@ _aclookup
 _acdest~ 0 \\<< _acbranch.? //
 _acdepth~ {~_acwidth~} \\== <-? //
 _acdest~ _acat# _acdepth; _acat~ _acroute _acdepth~ \\l=
 _acwalkpath..} _acwalkpath$
{_acroute _acspace \\#l
 {~_acwidth~} _acspace~ ge {{~_acwidth~} inc _acspace~ sub _acroom \\&&&} when
 {~_acprev~} {~_acpat~} commonbytes _acdepth#
 _acroute _acdepth~ _acparentid \\[l] _acparentid~ 0 add _acat#
 {~_acpat~} _acprev@ _acwalkpath.} '_acpath' ><
{_fstart _acpat@ {~_acpat~} bytelen _acwidth@
 {_acreset {~_acwidth~} _aclens \\l
 {~_acwidth~} 0 gt {_acpath
 _acpatterns~ {_acO~_acat~} \\l _acat~ _acown _acat~ \\l=} when _acpatterns;}
 {{invalid-pattern} _ffail} if _fgood} '_acadd' ><
{1 \\( _acadd \\)} 'flatpatternb' ><
{1 \\( asbytes _acadd \\)} 'flatpattern' ><

{_aclookup
 _acat~ 0 gt {{_acdest~ 0 lt {_acat~ 0 gt} when}
 {_acfail _acat~ _acback \\[l] _acback~ 0 add _acat# _aclookup} while} when
 _acdest~ 0 max 0 add _acat#} '_acadvance' ><
{{_acE~_acparent~} n~ _acchild \\[l] _acchild~ _acqueue \\l
 _acparent~ 0 gt
 {{~_acedges~} n~ 1 bytepart _acbyte@
 _acfail _acparent~ _acback \\[l] _acback~ 0 add _acat# _acadvance
 _acat~ _acfail _acchild~ \\l=
 _acstop _acat~ _acsuffix \\[l] _acsuffix~ _acdict _acchild~ \\l=
 _acsuffix~ 0 gt {_acown _acchild~ _acself \\[l] _acself~ 0 eq
 {_acsuffix~ _acstop _acchild~ \\l=} when} when} when} _aclink$
{Children are consecutive in breadth-first order. Reuse the queue as
 the target column. Each stop entry identifies the first output state.} //
{_acqueue n~ _acparent \\[l] _aclabels _acparent~ _acedges \\[l]
 _acqueue _acoffset \\#l _acoffset~ _acbase _acparent~ \\l=
 {~_acedges~} bytelen _aclink \\&&&} _acbreadth$
{_acown _acstop \\lcopy _acqueue \\l- 0 _acqueue \\l _acsize~ _acbreadth \\&&& 1 _acbuilt#} '_acbuild' ><

{_fstart _fseek _fgood
 {_acbuilt~ 0 eq {_acbuild} when
 {~_fkey~} _acprefix@ {~_fkl~} _acplen@ _flo~ _acrow#
 0 _acpos# 0 _acbytes# 0 _acout# 2 _fcursor#} when _fgood} '_acstart' ><
{1 \\( _acstart \\)} 'flatsearchb' ><
{1 \\( asbytes _acstart \\)} 'flatsearch' ><
{0 _fcursor# {end} _ffail} '_acend' ><
{_acrow~ _fn~ lt
 {_fkeys _acrow~ _ackey \\[l]
 {~_ackey~} {~_acprefix~} commonbytes {~_acplen~} eq
 {_fvalues _acrow~ _acvalue \\[l] _acrow;
 {~_acvalue~} bytelen _acbytes# 0 _acpos# 0 _acat#}
 {_acend} if} {_acend} if} '_acnextrow' ><
{{~_acvalue~} _acpos~ _acat~ _aclabels _acbase _acqueue _acfail _acstop _acpos _acat \\byte_walk
 {_acstop _acat~ _acresult \\[l] _acresult~ 0 add _acout# 0 _acix#}
 {{invalid-search-table} _ffail} if} '_acstep' ><
{_acpos~ _acbytes~ lt {_acstep} {_acnextrow} if} '_acwalk' ><
{{_acO~_acout~} _acix~ _acid \\[l] _acix;
 _aclens _acid~ _aclength \\[l] _acpos~ _aclength~ sub _acstartpos#
 {_acO~_acout~} _actotal \\#l _acix~ _actotal~ eq
 {_acdict _acout~ _acback \\[l] _acback~ 0 add _acout# 0 _acix#} when} '_acemit' ><
{_fstart _fcursor~ 2 ne {{cursor-invalid} _ffail} when
 _acsize~ 1 eq {_fgood {_acend} when} when
 {_fgood {_acout~ 0 eq} when} {_acwalk} while
 _fgood {_acemit} when} '_acnext' ><
{0 \\( _acnext _fgood {{~_ackey~} _acid~ _acstartpos~} {{} 0 0} if _fgood \\)} 'flathitb' ><
{0 \\( _acnext _fgood {{~_ackey~} _futf _acid~ _acstartpos~} {{} 0 0} if _fgood \\)} 'flathit' ><
\\)
`,"std/flatstage.s":`{std/flatstage.s  One packed checkpoint followed by synced raw batches.
 All offsets are bytes. The length checksum distinguishes a torn payload
 from a corrupted size. No frame is applied before validation.} //
0 \\( _flatstage.s~ 1 \\= \\) <-?
0 \\( 1 _flatstage.s#
std/flatsdb.s.
std/sys.s.

{_stop@ _stcount; {~_stop~} bytelen _stpending~ add _stpending#
 _stpending~ 1048568 le {_stcount~ 4095 le} when {{~_stop~} _stops \\l} when} '_strecord' ><
{{~_fkey~} bytelen le16 _stkl@ {~_fval~} bytelen le16 _stvl@
 {00~_stkl~~_stvl~~_fkey~~_fval~} _strecord} '_stput' ><
{{~_fkey~} bytelen le16 _stkl@ {01~_stkl~0000~_fkey~} _strecord} '_stdel' ><
{0 _stpending# 0 _stcount# _stops \\l-} '_stclean' ><
{_fstart _stlive~ 1 ne {{no-stage} _ffail} when} '_stcheck' ><
{_stcheck _stready _fgood {_sttail~ 0 gt {{repair-tail} _ffail} when} when} '_stwritable' ><
{0 \\( _stlive~ 1 eq {_stseq~} {0} if \\)} 'flatstageseq' ><
{0 \\( _stlive~ 1 eq {_stwater~} {0} if \\)} 'flatstagepacked' ><
{0 \\( _stlive~ 1 eq {_sttail~} {0} if \\)} 'flatstagetail' ><
{0 \\( _stlive~ 1 eq {_stcount~} {0} if \\)} 'flatstagepending' ><

{0 \\( _stlive~ 1 eq {_stlog~} {0} if \\)} 'flatstagebacklog' ><

{_stpayload@ {~_stpayload~} bytelen le32 _stlen@
 {~_stlen~} crc32 le32 _stguard@ {~_stpayload~} crc32 le32 _stsum@
 {~_stlen~~_stguard~~_stsum~~_stpayload~}} '_stframe' ><
{_stimage@ le32 _sttx@ {~_sttx~~_stimage~} _stframe _sthead@
 {464c415453544731~_sthead~}} '_stheader' ><
{_fstart _stfile@ 0 {} _stheader _stnew@
 {~_stfile~} {-} {~_stnew~} publishbytes
 {drop flatdbshared {~_stnew~} _stbase@ {~_stfile~} _stpath@
  0 _stlog# 0 _sttail# 0 _stseq# 0 _stwater# 1 _stlive#} {_ffail} if _fgood} '_stcreate' ><
{1 \\( _stcreate \\)} 'flatstagecreate' ><

{_stops n~ _stop \\[l] {~_stchunk~~_stop~} _stchunk@
 n~ 64 mod 63 eq {{~_stbody~~_stchunk~} _stbody@ {} _stchunk@} when} _stjoin$
{_stseq~ inc le32 _sttx@ _stcount~ le32 _stn@
 {~_sttx~~_stn~} _stbody@ {} _stchunk@ _stcount~ _stjoin \\&&&
 {~_stbody~~_stchunk~} _stframe _stextra@
 {~_stpath~} {~_stbase~} {~_stextra~} appendbytes
 {drop {~_stbase~~_stextra~} _stbase@ _stseq; _stpending~ 20 add _stlog~ add _stlog# monoms _stchanged# _stclean} {_ffail} if
 {} _stchunk@ {} _stbody@ {} _stpayload@ {} _stextra@} '_stappend' ><
{0 \\( _stwritable _fgood {_stseq~ 4294967295 ge {{sequence-limit} _ffail} when
 _stpending~ 1048568 gt {{batch-too-large} _ffail} when
 _stcount~ 4095 gt {{batch-too-large} _ffail} when} when
 _fgood {_stcount~ 0 gt {_stappend} when} when _fgood \\)} 'flatstagecommit' ><

{_stnew@ {~_stpath~} {~_stbase~} {~_stnew~} publishbytes
 {drop {~_stnew~} _stbase@ 0 _sttail#} {_ffail} if} '_streplace' ><
{0 \\( _stcheck _stready _fgood {_sttail~ 0 gt
 {{~_stbase~} 0 {~_stbase~} bytelen _sttail~ sub bytepart _streplace} when} when _fgood \\)} 'flatstagerepair' ><
{_dbtxn~ _stprevtx# _dbkeep~ _stprevkeep# _dbsaving~ _stprevsaving#
 _dbhits~ _stprevhits# _dbwrites~ _stprevwrites# _dbedited~ _stprevedit#
 {~_fbase~} _stprevbase@
 0 _stlive# flatdbcommit 1 _stlive#
 _fgood {_stseq~ {~_fbase~} _stheader _streplace} when
 _fgood {_stseq~ _stwater# 0 _stlog#}
 {{~_stprevbase~} _fbase@ _stprevtx~ _dbtxn# _stprevkeep~ _dbkeep#
 _stprevsaving~ _dbsaving# _stprevhits~ _dbhits# _stprevwrites~ _dbwrites#
 _stprevedit~ _dbedited# 0 _findex# 0 _dbfast#} if
 {} _stprevbase@ {} _stimage@ {} _sthead@ {} _stpayload@ {} _stnew@} '_stpack' ><
{0 \\( _stwritable _fgood {_stcount~ 0 gt {{uncommitted-edits} _ffail} when} when
 _fgood {_stseq~ _stwater~ gt {_stpack} when} when _fgood \\)} 'flatstagepack' ><

{{invalid-stage} _ffail} '_stbad' ><
{_sttotal~ _stpos~ sub _stshort#} '_sttorn' ><
{_stwidth# {~_stinput~} _stpos~ _stwidth~ bytepart} '_stpeek' ><
{_stwidth# {~_stdata~} _stcursor~ _stwidth~ bytepart _sttaken@ _stcursor~ _stwidth~ add _stcursor# {~_sttaken~}} '_sttake' ><
{12 _stpeek _stfields@
 {~_stfields~} 0 4 bytepart _stlength@
 {~_stlength~} crc32 {~_stfields~} 4 4 bytepart levalue ne {_stbad} when
 {~_stlength~} levalue _stbytes#
 _stbytes~ 1048576 gt {_stbad} when _stbytes~ 4 lt {_stbad} when
 _fgood {_stbytes~ 12 add _sttotal~ _stpos~ sub gt {_sttorn}
 {_stpos~ 12 add _stpos# _stbytes~ _stpeek _stdata@
 {~_stdata~} crc32 {~_stfields~} 8 4 bytepart levalue ne {_stbad} when
 _stpos~ _stbytes~ add _stpos# 0 _stcursor#} if} when} '_streadframe' ><
{_sttotal~ _stpos~ sub 12 lt {_sttorn} {_streadframe} if} '_stnext' ><
{_stbytes~ _stcursor~ sub 5 lt {_stbad}
 {1 _sttake levalue _sttag# 2 _sttake levalue _stk# 2 _sttake levalue _stv#
 _sttag~ 1 gt {_stbad} when _stk~ 1000 gt {_stbad} when
 _sttag~ 1 eq {_stv~ 0 ne {_stbad} when} when
 _stk~ _stv~ add _stbytes~ _stcursor~ sub gt {_stbad} when
 _fgood {_stk~ _sttake _stkey@ _sttag~ 0 eq {_stv~ _sttake _stval@ {~_stkey~} {~_stval~} flatputb} {{~_stkey~} flatdelb} if} when} if} '_stedit' ><
{_fgood {_stedit} when} _steditone$
{_stbytes~ 8 lt {_stbad}
 {4 _sttake levalue _stlast~ inc ne {_stbad} when
 4 _sttake levalue _stnum# _stnum~ 1 lt {_stbad} when _stnum~ 4095 gt {_stbad} when
 _fgood {_stnum~ _steditone \\&&& _stcursor~ _stbytes~ ne {_stbad} when _stlast;} when} if} '_streplay' ><
{_stnext _fgood {_stshort~ 0 eq {_streplay} when} when} '_stbatch' ><

{Validate the embedded root with the shared encoder. Keep the current
 workspace and its pending operations until the whole log succeeds.} //
{_stbytes~ 4 sub _stextent#
 _stextent~ 4096 mod 0 ne {_stbad} when
 _stextent~ 24576 lt {_stbad} when _stextent~ 540672 gt {_stbad} when
 _fgood {_stextent~ _sttake _dbinput@ _stextent~ 4096 div _dbextent#
 0 _dbfast# 0 _findex# _dbchoose
 _fgood {_shactive~ 1 ne {_stbad} when} when} when} '_stroot' ><
{_fn~ _stoldn# _fwide~ _stwide# _stlive~ _stattached# _dbedited~ _stedited#
 _fkeys _stkeys \\lcopy _fvalues _stvalues \\lcopy
 0 _stlive# 0 _dbfast# 0 _findex#} '_stsave' ><
{_stsave _fkeys \\l- _fvalues \\l- 0 _fn# 1 _fwide#
 _stinitial~ 0 gt {_dbtotal~ _fn# _fn~ _finstall \\&&&} when} '_stbegin' ><
{_stkeys _fkeys \\lcopy _stvalues _fvalues \\lcopy _stoldn~ _fn#
 _stattached~ _stlive# _stwide~ _fwide# _stedited~ _dbedited#} '_strestore' ><
{_stpos~ _stresume# _sttotal~ _stpos~ sub _stshort~ sub _stremain#
 _stpos~ _stlogstart~ sub _stlog# monoms _stchanged#
 _stlast~ _stseq# _stshort~ _sttail# 1 _stlive#} '_stprogress' ><
{_stclean 0 _dbhits# 0 _dbwrites# 0 _fcursor# 0 _gemvalid# {} _fpath@
 _stinitial~ 0 gt
 {_ardone _dbtx~ _dbtxn# _dbpg~ 2 add _dbkeep# {~_dbinput~} _fbase@}
 {0 _dbtxn# 0 _dbkeep# 0 _dbsaving# 1 _dbshared# 1 _dbpool# 1 _dbsq# 1 _dbx# {} _fbase@} if
 _stinitial~ _stlast~ ne {1 _dbedited#} {0 _dbedited#} if
 {~_stinput~} _stbase@ {~_stfile~} _stpath@ _stinitial~ _stwater#
 _stprogress} '_staccept' ><
{_stlast~ _stbudget~ add _stlimit#
 {_fgood {_stshort~ 0 eq} when {_stpos~ _sttotal~ lt} when
 {_stlast~ _stlimit~ lt} when} {_stbatch} while} '_strun' ><
{_stbegin _strun
 _fgood {_staccept} {_strestore} if
 _stkeys \\l- _stvalues \\l-} '_stscan' ><
{_stinput@ {~_stinput~} bytelen _sttotal# 0 _stshort# 0 _stpos#
 _sttotal~ 24 lt {_stbad} when
 _fgood {8 _stpeek 464c415453544731 differ {_stbad} when} when
 _fgood {8 _stpos# _stnext _stshort~ 0 gt {_stbad} when} when
 _fgood {4 _sttake levalue _stinitial# _stinitial~ _stlast#
 _stinitial~ 0 eq {_stbytes~ 4 ne {_stbad} when} {_stroot} if} when
 _fgood {_stpos~ _stlogstart# _stscan} when {} _stinput@ {} _stdata@} '_stdecode' ><
{0 \\( 4294967296 _stbudget# \\) _stdecode} '_stload' ><
{1 \\( _fstart _stfile@ {~_stfile~} 0 0 readbytes {_stload} {_ffail} if _fgood \\)} 'flatstageopen' ><
{0 \\( _stcheck _stready _fgood {{~_stpath~} _stfile@ {~_stbase~} _stload} when _fgood \\)} 'flatstagerollback' ><
{0 \\( _stlive~ 1 eq {{~_stbase~} bytelen} {0} if \\)} 'flatstagebytes' ><

{Keep a byte offset into a pinned snapshot. Only complete verified batches
 become visible. A short tail is classified when its frame is reached.} //
{0 \\( _stlive~ 1 eq {_stremain~} {0} if \\)} 'flatstageremaining' ><
{{invalid-replay-budget} _ffail} '_stbadbudget' ><
{1 \\( le32 {levalue _stbudget# _stbudget~ 1 lt {_stbadbudget} when}
 {drop _stbadbudget} if \\)} '_stbudgetcheck' ><
{2 \\( _fstart _stbudgetcheck _stfile@
 _fgood {{~_stfile~} 0 0 readbytes {_stdecode} {_ffail} if} when _fgood \\)} 'flatstageopenstep' ><

{_stsave _stseq~ _stlast# 0 _stshort# _stpos~ _stlog~ sub _stlogstart#
 _strun _fgood {{~_stinput~} _stbase@ _stprogress} {_strestore} if
 _stkeys \\l- _stvalues \\l- {} _stinput@ {} _stdata@} '_stextend' ><
{1 \\( _stcheck _fgood {_stbudgetcheck} {drop} if
 _fgood {_stremain~ 0 gt
 {{~_stbase~} _stinput@ _stresume~ _stpos# _stpos~ _stremain~ add _sttotal# _stextend} when} when _fgood \\)} 'flatstageadvance' ><

{Refresh only a clean view. A replacement or shrink requires explicit open.
 Verify all previously seen bytes before trusting the in-memory index.} //
{_stinput@ {~_stbase~} bytelen _stpos#
 {~_stbase~} {~_stinput~} commonbytes _stpos~ ne {{stage-replaced} _ffail}
 {{~_stinput~} bytelen _sttotal# _sttotal~ _stpos~ gt {_stextend} when} if
 {} _stinput@} '_strefresh' ><
{1 \\( _stwritable _fgood {_stbudgetcheck} {drop} if
 _fgood {_stcount~ 0 gt {{uncommitted-edits} _ffail} when} when
 _fgood {{~_stpath~} 0 0 readbytes {_strefresh} {_ffail} if} when _fgood \\)} 'flatstagerefresh' ><
\\)
`,"std/flatwrite.s":`{std/flatwrite.s  Guarded direct replacement for inline v11 trees.
 Keep block copies and changed ranges in the plan, never whole generations.} //
0 \\( _flatwrite.s~ 1 \\= \\) <-?
0 \\( 1 _flatwrite.s#
std/flatread.s.
{_pwbytes@ _pwpos# {~_pwbytes~} bytelen _pwn#
 _pwpos~ _pwn~ add _pwend# _pwend~ 4096 gt {_dbbad} when
 _fgood {_pwn~ 0 gt} when
 {{~_fraw~} 0 _pwpos~ bytepart _pwleft@
 {~_fraw~} _pwend~ 4096 _pwend~ sub bytepart _pwright@
 {~_pwleft~~_pwbytes~~_pwright~} _fraw@
 _pwpos~ le16 _pwloc@ _pwn~ le16 _pwlen@
 {~_pwparts~~_pwloc~~_pwlen~~_pwbytes~} _pwparts@ _pwchanges;} when} '_pwedit' ><
{_pwdst@ _pwsrc# _pwsrc~ le16 _pwfrom@ {~_pwdst~} le16 _pwto@
 _pwchanges~ le16 _pwhow@
 {~_pwplan~~_pwfrom~~_pwto~~_pwhow~~_pwparts~} _pwplan@} '_pwemit' ><
{_prslot~ sub _dbslot~ add} '_pwmove' ><
{_fc~ _pwstart# 4 _ftake levalue _pwchild# 4 _ftake levalue 0 ne {_dbbad} when
 _pwchild~ _prslot~ 2 add lt {_dbbad} when _pwchild~ _prslot~ sub 2 mod 0 ne {_dbbad} when
 _pwchild~ _prid~ ge {_dbbad} when _fgood {_pwstart~ _pwchild~ _pwmove le8 _pwedit} when} '_pwlink' ><
{_fgood {n~ _prkeyat _fgood {_pwlink} when} when} _pwsep$
{16 _fc# 1 _ftake levalue _prplen# 2 _ftake levalue _pwkids#
 _pwlink _prplen~ _ftake _prprefix@ _fc~ _prdir#
 _prdir~ _pwkids~ 2 mul add _prstart# _prstart~ 4096 gt {_dbbad} when
 _fgood {_pwkids~ _pwsep \\&&&} when} '_pwbranch' ><
{_prslot~ 2 add n~ 2 mul add _prpage _fraw@
 {} _pwparts@ 0 _pwchanges#
 {~_fraw~} 4 1 bytepart _pwkind@
 {~_pwkind~} 0b same {_pwbranch}
 {{~_pwkind~} 0a same {_prid~ _pwleaf~ eq {_pwvaluepos~ {~_pwvalue~} _pwedit} when}
 {{requires-inline-tree} _ffail} if} if
 _fgood {_pwchanges~ 0 gt
 {0 {~_fraw~} 4 4092 bytepart crc32 le32 _pwedit} when
 {~_fraw~} 0 4 bytepart _pwcrc@ _dbpg~ _dbid _pwid@
 {~_dbchecks~~_pwid~~_pwcrc~} _dbchecks@
 _prid~ _dbpg~ _pwemit _dbpg~ 2 add _dbpg# _dbcount;} when} '_pwpage' ><
{_fgood {_pwpage} when} _pwcopy$
{_pwfull@ _pwtoid@ _pwfromid# {00000010~_pwfull~} _pwparts@ 1 _pwchanges# _pwfromid~ {~_pwtoid~} _pwemit} '_pwreplace' ><
{_prtx~ inc _dbtx# _dbtx~ 2 mod _dbslot# _dbinit {} _pwplan@
 {~_prmeta~} 56 4 bytepart levalue _dbtotal#
 {~_prmeta~} 64 4 bytepart levalue _pwmove _dbroot#
 0 _arroot# 0 _arrefs# _prspan~ 2 div _pwcopy \\&&&
 _fgood {_dbfinish _dbout 0 _pwlist \\[l]
 _prlist~ _dbpg~ {~_pwlist~} _pwreplace
 _prslot~ _dbslot~ {~_dbmeta~} _pwreplace
 {~_prpath~} {~_prguard~} 4096 {~_pwplan~} batchbytes
 {_pwwritten# _dbtx~ _pwtxn#} {_ffail} if} when} '_pwsave' ><
{A direct shared write copies only the selected leaf. Stable logical
 child IDs leave all ancestors and siblings untouched.} //
{_prtx~ inc _dbtx# _dbtx~ 2 mod _dbslot# {} _pwplan@ {} _pwparts@ 0 _pwchanges#
 _prleafphys~ 2 mod 0 eq {_prleafphys~ inc} {_prleafphys~ dec} if _pwnew#
 _pwvaluepos~ {~_pwvalue~} _pwedit
 0 {~_fraw~} 4 4092 bytepart crc32 le32 _pwedit
 _prleafphys~ _pwnew~ _pwemit
 _prleafid~ 2 sub 6 mul 36 add _pwentry#
 {~_prchecks~} 36 _pwentry~ 36 sub bytepart _pwbefore@
 _prspan~ 6 mul 36 add _pwendlist# _pwentry~ 12 add _pwafterpos#
 {~_prchecks~} _pwafterpos~ _pwendlist~ _pwafterpos~ sub bytepart _pwafter@
 _pwnew~ _dbid _pwptr@ {~_fraw~} 0 4 bytepart _pwcrc@
 _dbinit {~_pwbefore~~_pwptr~~_pwcrc~~_pwafter~} _dbchecks@
 _prspan~ 2 div _dbcount# _prspan~ 2 add _dbpg#
 {~_prmeta~} 56 4 bytepart levalue _dbtotal#
 {~_prmeta~} 64 4 bytepart levalue _dbroot#
 {~_prmeta~} 72 4 bytepart levalue _arroot#
 {~_prmeta~} 80 4 bytepart levalue _arrefs#
 _fgood {_dbfinish _dbout 0 _pwlist \\[l]
 _prlist~ _dbslot~ 2 add {~_pwlist~} _pwreplace
 _prslot~ _dbslot~ {~_dbmeta~} _pwreplace
 {~_prpath~} {~_prguard~} 4096 {~_pwplan~} batchbytes
 {_pwwritten# _dbtx~ _pwtxn# _dbcount~ dec _pwshared#} {_ffail} if} when} '_pwshare' ><
{_pwexpect@ _pwvalue@ _pwkey@ _pwpath@ 0 _pwwritten# 0 _pwtxn# 0 _pwshared#
 {~_pwpath~} {~_pwkey~} flatpeekb drop
 _fgood {_prtx~ {~_pwexpect~} ne {{stale-transaction} _ffail} when
 _prtx~ 4294967295 ge {{transaction-limit} _ffail} when
 _shactive~ 1 eq
 {{~_dbdata~} 0 1 bytepart 00 differ {{requires-inline-value} _ffail} when}
 {_arlen~ 0 ne {_arx~ 1 eq} unless {{requires-inline-tree} _ffail} when} if
 _ftype~ 1 eq {{requires-inline-tree} _ffail} when} when
 _fgood {{~_pwvalue~} bytelen _pwwidth@
 {{~_fv~} bytelen {~_pwwidth~} ne {{width-changed} _ffail} when}
 {{invalid-value} _ffail} if} when
 _fgood {_prid~ _pwleaf# _fc~ {~_pwwidth~} sub _pwvaluepos# _shactive~ 1 eq {_pwshare} {_pwsave} if} when _fgood} '_pwpoke' ><
{4 \\( _pwpoke \\)} 'flatpokeb' ><
{4 \\( _pwarg@ asbytes _pwtext@ asbytes {~_pwtext~} {~_pwarg~} _pwpoke \\)} 'flatpoke' ><
{0 \\( _pwwritten~ \\)} 'flatpokewritten' ><
{0 \\( _pwshared~ \\)} 'flatpokeshared' ><
{0 \\( _pwtxn~ \\)} 'flatpoketxn' ><
{Structural replacements use scratch lists and a guarded disk image.
 The active workspace keeps its keys, edits, cursor and checkpoint.} //
{_uplo~ _uphi~ lt {_uplo~ _uphi~ add _upsum#
 _upsum~ _upsum~ 2 mod sub 2 div _upmid#
 _fnewk _upmid~ _upkey \\[l]
 {~_upkey~} {~_pwkey~} byteorder 0 lt {_upmid~ inc _uplo#} {_upmid~ _uphi#} if} when} _upseek$
{0 _uplo# _dbtotal~ _uphi# 12 _upseek \\&&&
 _uplo~ _dbtotal~ lt {_fnewk _uplo~ _upkey \\[l] {~_upkey~} {~_pwkey~} byteorder 0 eq} when
 {{~_pwvalue~} _fnewv _uplo~ \\l=} {{missing} _ffail} if} '_upset' ><
{{~_pwpath~} 0 0 readbytes {_dbinput@} {_ffail} if
 _fgood {{~_dbinput~} bytelen _uplength#
 _uplength~ 4096 mod 0 ne {_dbbad} when _uplength~ 540672 gt {_dbbad} when
 {~_dbinput~} 0 8192 bytepart {~_prguard~} differ {{file-changed} _ffail} when} when
 _fgood {_uplength~ 4096 div _dbextent# _prtx~ _dbtx# _dbtry} when
 _fgood {_upset} when
 _fgood {{~_fbase~} _upbase@ _dbkeep~ _upkeep#
 {~_dbinput~} _fbase@ _dbsizein~ _dbkeep# _dbspan~ _sholdcount#
 0 _shloading# _prtx~ inc _dbtx# _dbbuild
 _fgood {_shpublish} when
 {~_upbase~} _fbase@ _upkeep~ _dbkeep# {} _upbase@} when
 _fgood {{~_pwpath~} {~_dbinput~} {~_dbfile~}
 {~_dbfile~} bytelen _uplength~ eq
 {4096 _dbslot~ patchbytes {_pwwritten#} {_ffail} if}
 {publishbytes {drop {~_dbfile~} bytelen 4096 div _pwwritten#} {_ffail} if} if
 _fgood {_dbtx~ _pwtxn# _dbreused~ _pwshared#} when} when} '_uprebuild' ><
{With no arena a resized value can stay on the same leaf. Repack
 its slot directory and canonical length fields using the tree encoder.} //
{_fnewk \\l- _fnewv \\l- 1 _freading# _fcheck 0 _freading#
 _fgood {_fnum~ _dbtotal# _upset} when
 _fgood {0 _dbslot# 0 _shloading# 0 _sholdcount# _dbinit
 {_fnewk} _dbkeylist@ {_dbvals} _dbvallist@ _dbvals \\l-
 0 _dbbranch# 0 _dbfirst# _dbtotal~ _dbend#
 _dbtotal~ _dbencodeone \\&&& _dbnode
 _dbsplit~ 1 eq {_fstart _uprebuild}
 {_fgood {_dbout 0 _pwvalue \\[l] 0 _pwvaluepos# _pwshare} when} if} when} '_upresize' ><
{_pwexpect@ _pwvalue@ _pwkey@ _pwpath@ 0 _pwwritten# 0 _pwtxn# 0 _pwshared#
 {~_pwpath~} {~_pwkey~} flatpeekb drop
 _fgood {_shactive~ 1 ne {{requires-shared} _ffail} when
 _prtx~ {~_pwexpect~} ne {{stale-transaction} _ffail} when
 _prtx~ 4294967295 ge {{transaction-limit} _ffail} when} when
 _fgood {{~_pwvalue~} bytelen _pwwidth@
 {{~_pwwidth~} 65535 gt {{value-too-long} _ffail} when} {{invalid-value} _ffail} if} when
 _fgood {{~_dbdata~} 0 1 bytepart 00 same {{~_fv~} bytelen {~_pwwidth~} eq} when
 {_fc~ {~_pwwidth~} sub _pwvaluepos# _pwshare}
 {0 _dbfast# 0 _findex#
 _arlen~ 0 eq {{~_pwwidth~} 1000 lt} when {_upresize} {_uprebuild} if} if} when _fgood} '_upwrite' ><
{4 \\( _upwrite \\)} 'flatupdateb' ><
{4 \\( _pwarg@ asbytes _pwtext@ asbytes {~_pwtext~} {~_pwarg~} _upwrite \\)} 'flatupdate' ><
\\)
`,"std/gem.s":`{std/gem.s  gematria: ordinal, reduced and reverse ordinal sums over letters a-z} //
0 \\( _gem.s~ 1 \\= \\) <-?
0 \\(  1 _gem.s#
std/text.s.

{a 1 b 2 c 3 d 4 e 5 f 6 g 7 h 8 i 9 j 10 k 11 l 12 m 13 n 14 o 15 p 16 q 17 r 18 s 19 t 20 u 21 v 22 w 23 x 24 y 25 z 26} _ordt\`
{a 1 b 2 c 3 d 4 e 5 f 6 g 7 h 8 i 9 j 1 k 2 l 3 m 4 n 5 o 6 p 7 q 8 r 9 s 1 t 2 u 3 v 4 w 5 x 6 y 7 z 8} _redt\`
{a 26 b 25 c 24 d 23 e 22 f 21 g 20 h 19 i 18 j 17 k 16 l 15 m 14 n 13 o 12 p 11 q 10 r 9 s 8 t 7 u 6 v 5 w 4 x 3 y 2 z 1} _rordt\`

{_gc@ 0 \\( {~_gt~} {~_gc~} '\\0' \\?) \\)}                      '_gval' ><
{1 \\( lower chars {_gval} map sum \\)}                         '_gsum' ><
{0 \\( {~_ordt~} _gt\` \\) _gsum}                                 'ord' ><   {text \u2192 ordinal sum, a=1 \u2026 z=26} //
{ord}                                                          '_gord' ><
{0 \\( {~_redt~} _gt\` \\) _gsum}                                 'red' ><   {text \u2192 reduced sum, a=1 \u2026 i=9 j=1 \u2026} //
{0 \\( {~_rordt~} _gt\` \\) _gsum}                                'rord' ><  {text \u2192 reverse ordinal sum, a=26 \u2026 z=1} //
{_gw@ {~_gw~} {~_gw~} ord {~_gw~} red {~_gw~} rord}         'gem' ><   {text \u2192 text ord red rord} //
{1 \\( words {_gord} map \\)}                                      'ords' ><  {text \u2192 ord of each word} //

{The supplied gsum weights. Vowels are ordered a e o u i y.
 The shared weight for t and v is deliberate.} //
{a 1 e 2 o 3 u 4 i 5 y 6} _gvowels\`
{b 1 c 2 d 3 f 4 g 5 h 6 j 7 k 8 l 9 m 10 n 11 p 12 q 13 r 14 s 15 t 16 v 16 w 17 x 18 z 19} _gcons\`
{0 \\( {~_gvowels~} _gt\` \\) _gsum} 'vprice' ><
{0 \\( {~_gcons~} _gt\` \\) _gsum} 'cprice' ><
{_gtext@ {~_gtext~} ord {~_gtext~} rord} 'gpair' ><
{_gtext@ {~_gtext~} gpair _grev@ _gfwd@
 {~_gfwd~} {~_grev~} {~_gfwd~} {~_grev~} add {~_gfwd~} {~_grev~} mul
 {~_gfwd~} {~_grev~} sub {~_gtext~} vprice {~_gtext~} cprice
 0 \\( {~_gtext~} words count \\)} 'gprofile' ><

{Trial division with multiplicity. Skip even candidates after 2.} //
{_pfd~ _pff \\l _pfn~ _pfd~ \\/ =~ _pfn# _pfwalk..} _pfhit$
{_pfn~ 1 \\<<= \\<-? \\//
 _pfd~ _pfd~ \\* =~ _pfn~ \\>> _pfn~ _pff \\l? \\<-? \\//
 _pfn~ _pfd~ \\% =~ 0 \\== _pfhit..? \\<-? \\//
 _pfd; _pfd~ 3 \\>> _pfd;? \\// _pfwalk..} _pfwalk$
{1 \\( _pfn# _pff \\l- 2 _pfd# _pfwalk.. _pff spill \\)} 'pfactors' ><
{1 \\( pfactors sum \\)} 'pfsum' ><
{1 \\( chars sum \\)} 'digitsum' ><
{dup pfsum swap digitsum mul} 'pfstep' ><

{pfR uses the original digit sum for the first term only.
 The source starts its counter at -1, so limit 32 allows 33 terms.} //
{_pfcap~ 0 \\<< \\<-? \\//
 {x~_pfseen~x} {,~_pfnext~,} has \\<-? \\//
 {~_pfseen~~_pfnext~,} _pfseen@
 _pfnext~ _pfterms \\l _pfcap:
 _pfnext~ pfstep _pfnext# _pfmore..} _pfmore$
{2 \\( _pflim@ _pfstart@ {~_pflim~} _pfcap# _pfterms \\l- {,} _pfseen@
 {~_pfstart~} digitsum _pfds# {~_pfstart~} pfsum _pftotal#
 _pftotal~ _pfds~ mul _pfdp# _pfdp~ pfsum _pfds~ mul _pfnext#
 _pfmore.. _pfterms spill \\)} 'pfchain' ><
{2 \\( pfchain sum _pftotal~ add _pfend#
 _pftotal~ _pfds~ _pfdp~ _pfend~ _pfend~ digitsum dup _pfds~ add \\)} 'pfreport' ><

\\)
`,"std/gzip.s":`{std/gzip.s  One deterministic gzip member from hex or text.} //
std/streams.s.
0 frame _gzip.s~ 1 = endframe <-?
0 frame 1 _gzip.s#

{File budgets count bytes of input and expanded data separately.} //
{2 frame :limit@ :path@
    {~:limit~} le32 drop { {~:limit~} 0 gt } when
    {~:path~} {~:limit~}
    {gzip.fileopen {drop inflateall} when}
    {drop drop {invalid archive budget} no} if
 endframe} 'gunzipfilelimit' ><
{archivebudget gunzipfilelimit} 'gunzipfile' ><

{Magic, DEFLATE, no flags, epoch timestamp, default speed, unknown OS.} //
{1f8b08000000000000ff} 'gzip.header' ><
{10 8 add}             'gzip.overhead' ><   {header plus CRC and length} //

{1 frame :source@
    {~:source~} crc32   le32 :checksum@
    {~:source~} bytelen le32 :length@
    {~:checksum~~:length~}
 endframe} 'gzip.trailer' ><

{2 frame :body@ gzip.trailer :trailer@ gzip.header :header@
    {~:header~~:body~~:trailer~} yes
 endframe} 'gzip.assemble' ><

{dup bytelen gzip.overhead add bytecapacity gt
 {drop drop {gzip-too-large} no} {gzip.assemble} if} 'gzip.member' ><

{1 frame dup deflatebytes {gzip.member} {nip no} if endframe} 'gzipbytes' ><
{asbytes gzipbytes} 'gziptext' ><

{2 frame swap 0 0 readbytes {gzipbytes} when
    {{-} swap publishbytes} {nip no} if
 endframe} 'gzipfile' ><
endframe
`,"std/inflate.s":`{Incremental RFC 1951 decoder. The input cursor is the next unread
 byte. At most seven low-order bits survive a field read. One reader
 is active at a time. The first error survives until the next open.} //
std/bytes.s.
0 frame _inflate.s~ 1 = endframe <-?
0 frame 1 _inflate.s#

{32768} 'inflate.historySize' ><
{4096}  'inflate.chunkSize'   ><
{512}   'inflate.inputSize'   ><
{{~inflate.error~} {} same} 'inflate.ok' ><
{1 frame :reason@ inflate.ok {~:reason~} inflate.error@? // endframe} 'inflate.stop' ><

{A cache miss reads only the remaining compressed extent. Stored
 blocks bypass this cache and move the same absolute cursor.} //
{ inflate.at~ inflate.end~ ge {{truncated-input} inflate.stop} when
  inflate.ok not <-? //
  inflate.at~ inflate.base#
  inflate.end~ inflate.at~ sub inflate.inputSize min inflate.available#
  {~inflate.path~} inflate.at~ inflate.available~ readbytes
  {inflate.buffer@} {inflate.stop} if } inflate.refill$
{ inflate.at~ inflate.base~ sub inflate.available~ ge inflate.refill.? //
  inflate.ok not <-? //
  {~inflate.buffer~} inflate.at~ inflate.base~ sub 1 bytepart levalue inflate.octet#
  inflate.at;
  inflate.octet~ 2 inflate.have~ pow mul inflate.acc~ add inflate.acc#
  inflate.have~ 8 add inflate.have# } inflate.pull$
{ inflate.ok not <-? //
  inflate.have~ inflate.need~ ge <-? //
  inflate.pull. inflate.fill.. } inflate.fill$
{1 frame inflate.need# inflate.fill.
    2 inflate.need~ pow inflate.radix#
    inflate.acc~ inflate.radix~ mod inflate.value#
    inflate.acc~ inflate.value~ sub inflate.radix~ div inflate.acc#
    inflate.have~ inflate.need~ sub 0 max inflate.have#
    inflate.value~
 endframe} 'inflate.bits' ><
{0 inflate.have# 0 inflate.acc#} 'inflate.align' ><

{Canonical codes. Order symbols by length then numeric value.
 Read the entries as data. A bare lookup would ask the compiler to
 consider the script definitions in scope for each decoded value.
 The literal and distance alphabets occupy consecutive slices.} //
{16 17 18 0 8 7 9 6 10 5 11 4 12 3 13 2 14 1 15} inflate.order /l
{3 4 5 6 7 8 9 10 11 13 15 17 19 23 27 31 35 43 51 59 67 83 99 115 131 163 195 227 258} inflate.lengths /l
{0 0 0 0 0 0 0 0 1 1 1 1 2 2 2 2 3 3 3 3 4 4 4 4 5 5 5 5 0} inflate.lengthBits /l
{1 2 3 4 5 7 9 13 17 25 33 49 65 97 129 193 257 385 513 769 1025 1537 2049 3073 4097 6145 8193 12289 16385 24577} inflate.distances /l
{0 0 0 0 1 1 2 2 3 3 4 4 5 5 6 6 7 7 8 8 9 9 10 10 11 11 12 12 13 13} inflate.distanceBits /l
{inflate.counts l- inflate.symbols l- 0 inflate.start#} 'inflate.clearTrees' ><
{ 0 inflate.frequencies l } inflate.zero$
{ inflate.codes n~ inflate.start~ add inflate.width [l]
  {~inflate.width~} 0 eq <-? //
  inflate.frequencies {~inflate.width~} inflate.freq [l]
  {~inflate.freq~} inc inflate.frequencies {~inflate.width~} l=
  0 inflate.symbols l } inflate.count$
{ inflate.frequencies n~ inc inflate.freq [l]
  {~inflate.freq~} inflate.counts l
  {~inflate.next~} inflate.positions l
  {~inflate.next~} {~inflate.freq~} add inflate.next#
  inflate.free~ 2 mul {~inflate.freq~} sub inflate.free#
  inflate.free~ 0 lt {{oversubscribed-tree} inflate.stop} when } inflate.level$
{ inflate.codes n~ inflate.start~ add inflate.width [l]
  {~inflate.width~} 0 eq <-? //
  inflate.positions {~inflate.width~} inflate.place [l]
  n~ inflate.symbols {~inflate.place~} l=
  {~inflate.place~} inc inflate.positions {~inflate.width~} l= } inflate.placeSymbol$
{1 frame inflate.size#
    inflate.frequencies l- 16 inflate.zero &&&
    inflate.positions l- 0 inflate.positions l
    inflate.symbols inflate.next #l {~inflate.next~} inflate.firstSymbol#
    inflate.size~ inflate.count &&&
    1 inflate.free# 15 inflate.level &&&
    inflate.free~ 0 gt
      {inflate.complete~ 1 eq {{incomplete-tree} inflate.stop} when
       inflate.frequencies 1 inflate.ones [l] {~inflate.next~} inflate.firstSymbol~ sub {~inflate.ones~} ne {{incomplete-tree} inflate.stop} when} when
    inflate.size~ inflate.placeSymbol &&&
 endframe} 'inflate.tree' ><

{Read the transmitted code most significant bit first, subtracting
 the symbols at each shorter length before descending a level.} //
{ inflate.depth~ 15 == {{invalid-code} inflate.stop} when
  inflate.have~ 0 == inflate.pull.? //
  inflate.ok not <-? //
  {A single code bit needs no variable-width field or power operation.} //
  inflate.acc~ 2 % =~ inflate.bit#
  inflate.acc~ inflate.bit~ - =~ 2 / =~ inflate.acc#
  inflate.have:
  inflate.code~ 2 * =~ inflate.bit~ + =~ inflate.code#
  inflate.counts inflate.treeBase~ inflate.depth~ add inflate.freq [l]
  inflate.depth;
  inflate.code~ {~inflate.freq~} << <-? //
  inflate.code~ {~inflate.freq~} - =~ inflate.code#
  inflate.index~ {~inflate.freq~} + =~ inflate.index#
  inflate.descend.. } inflate.descend$
{ 0 inflate.depth# 0 inflate.code# 0 inflate.symbol#
  inflate.descend. inflate.ok not <-? //
  inflate.symbols inflate.index~ inflate.code~ add inflate.chosen [l]
  {~inflate.chosen~} inflate.symbol# } inflate.decode$
{0 inflate.treeBase# 0 inflate.index# inflate.decode.} 'inflate.literal' ><
{15 inflate.treeBase# {~inflate.distanceStart~} inflate.index# inflate.decode.} 'inflate.distance' ><

{ {~inflate.widthValue~} inflate.codes l } inflate.repeat$
{2 frame inflate.widthValue@ inflate.amount@
    {~inflate.amount~} inflate.repeat &&&
 endframe} 'inflate.run' ><
{inflate.clearTrees 0 inflate.complete#
 inflate.literalCount~ inflate.tree
 inflate.symbols inflate.distanceStart #l
 inflate.literalCount~ inflate.start# inflate.distanceCount~ inflate.tree} 'inflate.pair' ><
{inflate.codes l-
 144 8 inflate.run 112 9 inflate.run 24 7 inflate.run 8 8 inflate.run
 32 5 inflate.run 288 inflate.literalCount# 32 inflate.distanceCount# inflate.pair} 'inflate.fixed' ><

{ inflate.order n~ inflate.entry [l]
  3 inflate.bits inflate.codes {~inflate.entry~} l= } inflate.codeLength$
{ inflate.ok not <-? //
  inflate.codes inflate.used #l
  {~inflate.used~} inflate.required~ eq <-? //
  inflate.literal inflate.ok not <-? //
  1 inflate.copies# inflate.symbol~ inflate.repeated#
  inflate.symbol~ 16 eq
    {{~inflate.used~} 0 eq {{missing-previous-length} inflate.stop} when
     inflate.codes -1 inflate.previous [l] {~inflate.previous~} inflate.repeated#
     2 inflate.bits 3 add inflate.copies#} when
  inflate.symbol~ 17 eq {0 inflate.repeated# 3 inflate.bits 3 add inflate.copies#} when
  inflate.symbol~ 18 eq {0 inflate.repeated# 7 inflate.bits 11 add inflate.copies#} when
  inflate.copies~ {~inflate.used~} add inflate.required~ gt {{long-repeat} inflate.stop} when
  inflate.ok not <-? //
  inflate.copies~ inflate.repeated~ inflate.run
  inflate.expand.. } inflate.expand$
{ 5 inflate.bits 257 add inflate.literalCount#
  5 inflate.bits 1 add inflate.distanceCount#
  4 inflate.bits 4 add inflate.codeCount#
  inflate.literalCount~ 286 gt {{invalid-literal-count} inflate.stop} when
  inflate.ok not <-? //
  inflate.codes l- 19 0 inflate.run inflate.codeCount~ inflate.codeLength &&&
  inflate.clearTrees 1 inflate.complete# 19 inflate.tree
  inflate.codes l- inflate.literalCount~ inflate.distanceCount~ add inflate.required#
  inflate.expand. inflate.ok not <-? //
  inflate.codes 256 inflate.terminator [l]
  {~inflate.terminator~} 0 eq {{missing-terminator} inflate.stop} when
  inflate.pair } inflate.dynamic$

{A match may copy bytes it just produced. Double the known prefix
 until it covers the requested length, even for distance one.} //
{ inflate.known~ inflate.take~ ge <-? //
  {~inflate.piece~~inflate.piece~} inflate.piece@
  inflate.known~ 2 mul inflate.known#
  inflate.grow.. } inflate.grow$
{ inflate.take~ inflate.left~ gt {{expansion-limit} inflate.stop} when
  inflate.ok not <-? //
  {~inflate.out~~inflate.piece~} inflate.out@
  inflate.usedOut~ inflate.take~ add inflate.usedOut#
  inflate.left~ inflate.take~ sub inflate.left# } inflate.append$
{Most matches point into the current output. Read that slice directly.
 A match crossing a checkpoint needs only the tail of the history and
 the beginning of the current window. Overlap is handled by grow.} //
{ {~inflate.out~} inflate.usedOut~ inflate.back~ sub inflate.known~ bytepart inflate.piece@ } inflate.local$
{ {~inflate.history~} inflate.from~ inflate.known~ bytepart inflate.piece@ } inflate.prior$
{ inflate.back~ inflate.usedOut~ le inflate.local.? <-? //
  inflate.kept~ inflate.from~ sub inflate.tail#
  inflate.known~ inflate.tail~ le inflate.prior.? <-? //
  {~inflate.history~} inflate.from~ inflate.tail~ bytepart inflate.prefix@
  {~inflate.out~} 0 inflate.known~ inflate.tail~ sub bytepart inflate.suffix@
  {~inflate.prefix~~inflate.suffix~} inflate.piece@ } inflate.copy$
{ inflate.symbol~ 285 gt {{reserved-length} inflate.stop} when
  inflate.ok not <-? //
  inflate.symbol~ 257 sub inflate.lengthCode#
  inflate.lengths inflate.lengthCode~ inflate.minimum [l]
  inflate.lengthBits inflate.lengthCode~ inflate.extra [l]
  {~inflate.extra~} inflate.bits {~inflate.minimum~} add inflate.take#
  inflate.distance
  inflate.symbol~ 29 gt {{reserved-distance} inflate.stop} when
  inflate.ok not <-? //
  inflate.distances inflate.symbol~ inflate.minimum [l]
  inflate.distanceBits inflate.symbol~ inflate.extra [l]
  {~inflate.extra~} inflate.bits {~inflate.minimum~} add inflate.back#
  inflate.kept~ inflate.usedOut~ add inflate.back~ sub inflate.from#
  inflate.from~ 0 lt {{invalid-distance} inflate.stop} when
  inflate.ok not <-? //
  inflate.take~ inflate.back~ min inflate.known#
  inflate.copy.
  inflate.known~ inflate.take~ lt
    {inflate.grow. {~inflate.piece~} 0 inflate.take~ bytepart inflate.piece@} when
  inflate.append. } inflate.match$
{ inflate.literal inflate.ok not <-? //
  inflate.symbol~ 256 eq {0 inflate.active#} when
  inflate.active~ 0 eq <-? //
  inflate.symbol~ 256 lt
    {1 inflate.take# inflate.symbol~ le8 inflate.piece@ inflate.append.}
    {inflate.match.} if } inflate.compressed$

{Stored blocks and uncompressed ZIP entries share the bulk copy.} //
{ inflate.remaining~ 65535 inflate.usedOut~ sub min inflate.take#
  inflate.take~ 0 gt
   {{~inflate.path~} inflate.at~ inflate.take~ readbytes
    {inflate.piece@ inflate.append.
     inflate.at~ inflate.take~ add inflate.at#
     inflate.remaining~ inflate.take~ sub inflate.remaining#}
    {inflate.stop} if} when
  inflate.remaining~ 0 eq {0 inflate.active#} when } inflate.stored$
{ inflate.align 16 inflate.bits inflate.remaining#
  16 inflate.bits inflate.remaining~ add 65535 ne {{invalid-stored-length} inflate.stop} when
  inflate.at~ inflate.remaining~ add inflate.end~ gt {{truncated-block} inflate.stop} when } inflate.uncompressed$
{ 1 inflate.bits inflate.final# 2 inflate.bits inflate.kind#
  1 inflate.active#
  inflate.kind~ 0 eq {inflate.uncompressed.} when
  inflate.kind~ 1 eq {inflate.fixed} when
  inflate.kind~ 2 eq {inflate.dynamic.} when
  inflate.kind~ 3 eq {{reserved-block} inflate.stop} when } inflate.block$
{ inflate.ok not <-? //
  inflate.usedOut~ inflate.chunkSize ge <-? //
  inflate.active~ 0 eq
    {inflate.final~ 1 eq {1 inflate.done#} {inflate.block.} if} when
  inflate.done~ 1 eq <-? //
  inflate.ok not <-? //
  inflate.kind~ 0 eq {inflate.stored.} {inflate.compressed.} if
  inflate.pump.. } inflate.pump$

{A checkpoint owns only the last 32 KiB. Preserve the bit cursor,
 current code tables and partial stored-block length across pulls.} //
{ {~inflate.out~} inflate.crc~ crc32extend inflate.crc#
  inflate.written~ inflate.usedOut~ add inflate.written#
  inflate.kept~ inflate.usedOut~ add inflate.availableOut#
  inflate.availableOut~ inflate.historySize min inflate.kept#
  {~inflate.history~~inflate.out~} inflate.availableOut~ inflate.kept~ sub
    inflate.kept~ bytepart inflate.history@ } inflate.checkpoint$
{inflate.align 0 inflate.final# 0 inflate.active# 0 inflate.done# 0 inflate.remaining# 0 inflate.kind#
 {} inflate.history@ 0 inflate.kept# 0 inflate.crc# 0 inflate.written#} 'inflate.member' ><
{4 frame inflate.limit@ inflate.extent@ inflate.origin@ inflate.path@
   {} inflate.error@ 0 inflate.base# 0 inflate.available#
   {~inflate.limit~} le32 drop {{invalid-expansion-limit} inflate.stop} unless
   {~inflate.limit~} inflate.left# {~inflate.origin~} inflate.at# inflate.at~ {~inflate.extent~} add inflate.end#
   inflate.member
 endframe} 'inflate.open' ><
{ {} inflate.out@ 0 inflate.usedOut# inflate.pump.
  inflate.ok not <-? //
  inflate.checkpoint. } inflate.step$
{0 frame inflate.step.
    inflate.ok {{~inflate.out~} yes} {{~inflate.error~} no} if
 endframe} 'inflate.pullBlock' ><
endframe
`,"std/integers.s":`{std/integers.s  Exact little-endian unsigned cubes.
 Keep uncarried base-256 coefficients until the last pass. At 64
 bytes each coefficient is bounded by 64 * 64 * 255^3, below 2^36.
 No conversion of a complete wide integer to a floating point cell.} //
0 \\( _integers.s~ 1 \\= \\) <-?
0 \\( 1 _integers.s#
std/bytes.s.

{{~_icinput~} _icbase~ n~ add 1 bytepart levalue _icdigits \\l} _icread$
{0 _icsq \\l} _icsqzero$
{0 _icthird \\l} _iczero$
{_icdigits n~ _icb \\[l] _ici~ n~ add _icpos#
 _icsq _icpos~ _ics \\[l]
 _ica~ _icb~ mul _ics~ add _icsq _icpos~ \\l=} _icsquare$
{_icsq n~ _icb \\[l] _ici~ n~ add _icpos#
 _icthird _icpos~ _ics \\[l]
 _ica~ _icb~ mul _ics~ add _icthird _icpos~ \\l=} _icmultiply$
{n~ _ici# _icdigits _ici~ _ica \\[l]
 _ica~ 0 ne {_icwidth~ _icsquare \\&&&} when} _icrow$
{n~ _ici# _icdigits _ici~ _ica \\[l]
 _ica~ 0 ne {_icwidth~ 2 mul _icmultiply \\&&&} when} _icrow3$
{_icthird n~ _icraw \\[l] _icraw~ _iccarry~ add _iccell#
 _iccell~ 256 mod _iclow# _iccell~ _iclow~ sub 256 div _iccarry#
 _iclow~ le8 _icbyte@ {~_icword~~_icbyte~} _icword@} _icemit$
{n~ _icwidth~ mul _icbase#
 _icdigits \\l- _icsq \\l- _icthird \\l-
 _icwidth~ _icread \\&&& _icwidth~ 2 mul _icsqzero \\&&&
 _icwidth~ 3 mul _iczero \\&&& _icwidth~ _icrow \\&&& _icwidth~ _icrow3 \\&&&
 0 _iccarry# {} _icword@ _icwidth~ 3 mul _icemit \\&&&
 {~_icresult~~_icword~} _icresult@} _icchunk$
{{integer-width-error} no} '_icerror' ><
{_icwidth~ 1 ge {_icwidth~ 64 le} when
 {{~_icinput~} bytelen _iclen@ {{~_iclen~} 4096 le} when
 {{~_iclen~} _icwidth~ mod 0 eq} when
 {{} _icresult@ {~_iclen~} _icwidth~ div _icchunk \\&&& {~_icresult~} yes}
 {_icerror} if} {_icerror} if} '_icrun' ><
{2 \\( _icarg@ _icinput@ {~_icarg~} le8 _icvalid@
 {{~_icvalid~} levalue _icwidth# _icrun} {_icerror} if \\)} 'cubewords' ><
{1 \\( dup bytelen cubewords \\)} 'cubeint' ><
\\)
`,"std/line.s":`{std/line.s  the line as an array: every word here acts on the whole line; k ( \u2026 ) narrows it} //
0 \\( _line.s~ 1 \\= \\) <-?
0 \\(  1 _line.s#  0 _lv#
std/core.s.

{moving the line in and out of lists; _lv numbers nested uses} //
{\\## _d@ 0 \\( {~_d~} 0 \\>> \\) _drain1..?} _drain$
{_v@ 0 \\( {~_v~} {_dl~_lv~} \\l \\) _drain..} _drain1$

{0 \\( {_dl~_lv~} _N \\#l {~_N~} 0 \\>> \\) _pour1..?} _pour$
{0 \\( {_dl~_lv~} \\-l _gk -1 _c \\[l] {~$~} {~_c~} \\l \\) _pour..} _pour1$
{_k@ 0 \\( _lv; {_dl~_lv~} \\l- {~_k~} \\l- {~_k~} _gk \\l \\) _drain.. _pour.. 0 \\( _gk \\-l _lv: \\)}   'gather' ><  {\u2026 name \u2192 : the line becomes list name} //

{0 \\( _sn -1 _c \\[l] _si -1 _i \\[l] {~_c~} _N \\#l {~_i~} {~_N~} \\<< \\) _spill1..?} _spill$
{0 \\( _sn -1 _c \\[l] _si -1 _i \\[l] {~_c~} {~_i~} _x \\[l] {~_i~} 1 _I \\+ {~_I~} _si -1 \\l= \\) {~_x~} _spill..} _spill1$
{_k@ 0 \\( {~_k~} _sn \\l 0 _si \\l \\) _spill.. 0 \\( _sn \\-l _si \\-l \\)}   'spill' ><  {name \u2192 \u2026 : list name onto the line, list kept} //

{_shw gather 0 \\( _shw spill \\> \\) _shw spill}       'show' ><   {\u2026 \u2192 \u2026 : print the line, keep it} //
{\\## _d@ \\// {~_d~}}                                  'count' ><  {\u2026 \u2192 n} //

{Numeric list folds. Read the named list without spilling it onto the line.} //
{{~_lsrc~} n~ _litem \\[l] _lacc~ {~_litem~} \\+ =~ _lacc#} _lsum$
{{~_lsrc~} n~ _litem \\[l] _lacc~ {~_litem~} \\* =~ _lacc#} _lproduct$
{{~_lsrc~} n~ _litem \\[l] {~_litem~} _lacc~ \\<< {~_litem~} _lacc#? \\// n~ 0 \\== {~_litem~} _lacc#? \\//} _lmin$
{{~_lsrc~} n~ _litem \\[l] {~_litem~} _lacc~ \\>> {~_litem~} _lacc#? \\// n~ 0 \\== {~_litem~} _lacc#? \\//} _lmax$
{1 \\( _lsrc@ 0 _lacc# {~_lsrc~} _llen \\#l _llen~ _lsum \\&&& _lacc~ \\)} 'lsum' ><
{1 \\( _lsrc@ 1 _lacc# {~_lsrc~} _llen \\#l _llen~ _lproduct \\&&& _lacc~ \\)} 'lproduct' ><
{1 \\( _lsrc@ 0 _lacc# {~_lsrc~} _llen \\#l _llen~ _lmin \\&&& _lacc~ \\)} 'lmin' ><
{1 \\( _lsrc@ 0 _lacc# {~_lsrc~} _llen \\#l _llen~ _lmax \\&&& _lacc~ \\)} 'lmax' ><

{map, filter, fold, scan} //
{0 \\( {_dl~_lv~} _N \\#l {~_N~} 0 \\>> \\) _map1..?} _map$
{0 \\( _mq -1 _c \\[l] {_dl~_lv~} \\-l \\) {~$~} 1 \\( {~_c~} \\~ \\) _map..} _map1$
{_q@ 0 \\( _lv; {_dl~_lv~} \\l- {~_q~} _mq \\l \\) _drain.. _map.. 0 \\( _mq \\-l _lv: \\)}   'map' ><  {x\u2026 q \u2192 q(x)\u2026 : q sees one value at a time} //

{0 \\( {_dl~_lv~} _N \\#l {~_N~} 0 \\>> \\) _filter1..?} _filter$
{0 \\( _fq -1 _c \\[l] {_dl~_lv~} \\-l \\) {~$~} {~$~} 1 \\( {~_c~} \\~ \\// \\) drop! _filter..} _filter1$
{_q@ 0 \\( _lv; {_dl~_lv~} \\l- {~_q~} _fq \\l \\) _drain.. _filter.. 0 \\( _fq \\-l _lv: \\)}   'filter' ><  {x\u2026 q \u2192 x\u2026 : keep x where q leaves ow true} //

{0 \\( {_dl~_lv~} _N \\#l {~_N~} 0 \\>> \\) _fold1..?} _fold$
{0 \\( _oq -1 _c \\[l] {_dl~_lv~} \\-l \\) {~$~} {~_c~} \\~ _fold..} _fold1$
{_q@ \\## _d@ 0 \\( {~_d~} 0 \\== \\) \\<-? 0 \\( _lv; {_dl~_lv~} \\l- {~_q~} _oq \\l \\) _drain.. 0 \\( {_dl~_lv~} \\-l \\) {~$~} _fold.. 0 \\( _oq \\-l _lv: \\)}   'fold' ><  {x\u2026 q \u2192 r : q joins values left to right} //
{_q@ \\## _d@ 0 \\( {~_d~} 0 \\== \\) \\<-? 0 \\( _lv; {_dl~_lv~} \\l- \\) _drain.. {_dl~_lv~} spill 0 \\( {_dl~_lv~} \\l- _lv: \\) {_swap ~_q~} fold}   'foldr' ><  {x\u2026 q \u2192 r : q joins values right to left} //
{_q@ {_over _swap ~_q~} fold}                                                       'scan' ><  {x\u2026 q \u2192 running results} //

{0 \\( _lv; {_dl~_lv~} \\l- \\) _drain.. {_dl~_lv~} spill 0 \\( {_dl~_lv~} \\l- _lv: \\)}   'rev' ><  {a b c \u2192 c b a} //
{0 {_add} fold}                                        'sum' ><      {x\u2026 \u2192 total} //
{1 {_mul} fold}                                        'product' ><  {x\u2026 \u2192 product} //
{{_max} fold}                                          'most' ><     {x\u2026 \u2192 largest} //
{{_min} fold}                                          'least' ><    {x\u2026 \u2192 smallest} //
{1 \\( _n@ 0 {_inc _dup} {~_n~} times drop \\)}           'iota' ><     {n \u2192 1 2 \u2026 n} //
{1 \\( _n@ 0 {_dup _inc} {~_n~} times drop \\)}           'til' ><      {n \u2192 0 1 \u2026 n-1} //
{_n@ \\## _d@ 0 \\( {~_d~} {~_n~} sub 0 max _k@ \\) {~_k~} \\( _trash gather \\)}            'take' ><  {x\u2026 n \u2192 first n} //
{_n@ \\## _d@ 0 \\( {~_d~} {~_n~} sub 0 max _k@ \\) {~_k~} \\( _keep gather \\) \\// _keep spill}   'skip' ><  {x\u2026 n \u2192 all but the first n} //

{sort: insertion through the line itself} //
{0 \\( {_dl~_lv~} _N \\#l {~_N~} 0 \\>> \\) _sort1..?} _sort$
{0 \\( {_dl~_lv~} \\-l {~$~} _sx\` \\) _ins.. {~_sx~} _unst.. _sort..} _sort1$
{\\## _d@ 0 \\( {~_d~} 0 \\>> \\) _ins1..?} _ins$
{_y@ 0 \\( {~_y~} {~_sx~} \\>> \\) {~_y~} _ins2..?} _ins1$
{_y@ 0 \\( {~_y~} {_st~_lv~} \\l \\) _ins..} _ins2$
{0 \\( {_st~_lv~} _N \\#l {~_N~} 0 \\>> \\) _unst1..?} _unst$
{0 \\( {_st~_lv~} \\-l \\) {~$~} _unst..} _unst1$
{0 \\( _lv; {_dl~_lv~} \\l- {_st~_lv~} \\l- \\) _drain.. _sort.. 0 \\( _lv: \\)}   'sort' ><  {x\u2026 \u2192 ascending} //

\\)
`,"std/logic.s":`{std/logic.s  gates on bits for the logic dialect: each takes its inputs from the line and leaves one bit} //
std/core.s.
0 \\( _logic.s~ 1 \\= \\) <-?
0 \\(  1 _logic.s#

{bits} //
{abs 1 min}                            'bit' ><    {a \u2192 1 if a\u22600, else 0} //
{}                                     'buf' ><    {a \u2192 a} //
{neg inc}                              'not' ><    {a \u2192 \xACa} //
{mul}                                  'and' ><    {a b \u2192 a\u2227b} //
{add 1 min}                            'or' ><     {a b \u2192 a\u2228b} //
{add 2 mod}                            'xor' ><    {a b \u2192 a\u2295b} //
{mul neg inc}                          'nand' ><   {a b \u2192 \xAC(a\u2227b)} //
{add 1 min neg inc}                    'nor' ><    {a b \u2192 \xAC(a\u2228b)} //
{add 2 mod neg inc}                    'xnor' ><   {a b \u2192 \xAC(a\u2295b)} //
`,"std/math.s":`{std/math.s  numbers: rounding, signs, ranges, integers, means, chance} //
0 \\( _math.s~ 1 \\= \\) <-?
0 \\(  1 _math.s#
std/line.s.

{rounding} //
{1 \\( 1 _mf \\% _mf~ \\)}                                   'frac' ><    {a \u2192 the part after the point, always \u2265 0} //
{_mx@ {~_mx~} {~_mx~} frac sub}                           'floor' ><   {a \u2192 largest whole \u2264 a} //
{neg floor neg}                                           'ceil' ><    {a \u2192 smallest whole \u2265 a} //
{0.5 add floor}                                           'round' ><   {a \u2192 nearest whole, halves up} //
{_mx@ {~_mx~} 0 lt {~_mx~} ceil? floor!}                  'trunc' ><   {a \u2192 whole part toward 0} //
{_md@ _mx@ 10 {~_md~} pow _mp@ {~_mx~} {~_mp~} mul round {~_mp~} div}   'places' ><  {a n \u2192 a rounded to n decimals} //

{signs and ranges} //
{_sx@ {~_sx~} 0 gt 1 0 drop? nip! {~_sx~} 0 lt 1 0 drop? nip! sub}      'sign' ><    {a \u2192 -1, 0 or 1} //
{_mh@ _ml@ {~_ml~} max {~_mh~} min}                       'clamp' ><   {a lo hi \u2192 a held within lo\u2026hi} //
{_mh@ _ml@ _mx@ {~_mx~} {~_ml~} ge 1 0 drop? nip! {~_mx~} {~_mh~} le 1 0 drop? nip! mul 1 eq}   'within' ><  {a lo hi \u2192 : ow = lo \u2264 a \u2264 hi} //
{_mt@ _mb@ _ma@ {~_ma~} {~_mb~} {~_ma~} sub {~_mt~} mul add}   'lerp' ><    {a b t \u2192 a + (b - a) t} //
{0.5 pow}                                                 'sqrt' ><    {a \u2192 square root} //
{dup mul}                                                 'sq' ><      {a \u2192 a\xB2} //
{sq swap sq add sqrt}                                     'hypot' ><   {a b \u2192 \u221A(a\xB2 + b\xB2)} //
{3.141592653589793}                                       'pi' ><      {\u2192 \u03C0} //

{whole numbers} //
{2 mod 0 eq}                                              'even' ><    {n \u2192 : ow = n is even} //
{even not}                                                'odd' ><     {n \u2192 : ow = n is odd} //
{2 \\( {0 ne} {_mb@ _ma@ {~_mb~} {~_ma~} {~_mb~} mod} while drop abs \\)}   'gcd' ><  {a b \u2192 greatest common divisor} //
{_mc@ _mk@ {~_mk~} {~_mc~} mul abs {~_mk~} {~_mc~} gcd div}               'lcm' ><  {a b \u2192 least common multiple} //
{1 \\( iota product \\)}                                    'fact' ><    {n \u2192 n!} //
{_mn@ 0 1 {_mb@ _ma@ {~_mb~} {~_ma~} {~_mb~} add} {~_mn~} times drop}     'fib' ><  {n \u2192 the n-th Fibonacci number, 0 1 1 2 \u2026} //
{1 \\( _mn@ {~_mn~} iota {_md@ {~_mn~} {~_md~} mod 0 eq} filter \\)}   'divisors' ><  {n \u2192 each divisor, ascending} //
{1 \\( divisors count \\) 2 eq}                         'prime' ><  {n \u2192 : ow = n is prime} //
{_mt@ _mf@ {~_mt~} {~_mf~} sub inc til {_ri@ {~_ri~} {~_mf~} add} map}   'range' ><   {a b \u2192 a a+1 \u2026 b} //

{the whole line} //
{\\## _mn@ sum {~_mn~} div}                                'mean' ><    {x\u2026 \u2192 the mean} //
{sort _mv gather 0 \\( _mv _mn \\#l \\) _mn~ 1 sub 2 div _mi@ 0 \\( _mv {~_mi~} floor _ma \\[l] _mv {~_mi~} ceil _mb \\[l] _mv \\l- \\) {~_ma~} {~_mb~} add 2 div}   'median' ><  {x\u2026 \u2192 the middle value, or the mean of the two middle ones} //

{chance: one generator for the run; seed it to repeat a run} //
{0 \\( \\#prng rn~ \\)}                                      'rand' ><    {\u2192 a float in [0, 1)} //
{1 \\( _mn@ rand {~_mn~} mul floor inc \\)}                 'dice' ><    {n \u2192 a whole number 1 \u2026 n} //
{1 \\( \\#prng \\// \\)}                                      'seed' ><    {n \u2192 : the generator starts again from n} //

\\)
`,"std/media.s":`{std/media.s  In-memory P6 images and signed PCM16 WAVE files as hex.
 Encode first, then choose whether and where to publish the finished bytes.} //
0 \\( _media.s~ 1 \\= \\) <-?
0 \\( 1 _media.s#
std/bytes.s.
std/math.s.

{-1 1 clamp 32768 mul round 32767 min dup 0 lt {65536 add} when le16} 'pcm16' ><
{{media-size-error} no} '_medFail' ><
{{~_medWidth~} le16 _medTest@
 {{~_medTest~} levalue _medW# _medW~ 0 gt} when
 {{~_medHeight~} le16 _medTest@} when
 {{~_medTest~} levalue _medH# _medH~ 0 gt} when
 {{~_medData~} bytelen _medN@} when
 {{~_medN~} _medW~ _medH~ mul 3 mul eq} when
 {{~_medW~ ~_medH~} asbytes _medDim@
  {50360a~_medDim~0a3235350a~_medData~} _medOut@
  {~_medOut~} bytelen drop {{~_medOut~} yes} {_medFail} if}
 {_medFail} if} '_medImage' ><
{3 \\( _medData@ _medHeight@ _medWidth@ _medImage \\)} 'ppmbytes' ><

{_medC~ 2 mul _medAlign#
 {~_medLen~} 36 add le32 _medSize@ {~_medLen~} le32 _medBytes@
 _medAlign~ le16 _medBlock@ _medRate~ _medAlign~ mul le32 _medSpeed@
 {52494646~_medSize~57415645666d7420100000000100~_medChannels~~_medHz~~_medSpeed~~_medBlock~100064617461~_medBytes~~_medData~} yes} '_medWave' ><
{{~_medCh~} le16 _medChannels@
 {{~_medChannels~} levalue _medC# _medC~ 1 2 within} when
 {{~_medSample~} le32 _medHz@} when
 {{~_medHz~} levalue _medRate# _medRate~ 1 768000 within} when
 {{~_medData~} bytelen _medLen@} when
 {{~_medLen~} 16777172 le} when
 {{~_medLen~} _medC~ 2 mul mod 0 eq} when
 {_medWave} {_medFail} if} '_medSound' ><
{3 \\( _medData@ _medCh@ _medSample@ _medSound \\)} 'wavbytes' ><
\\)
`,"std/mixture.s":`{std/mixture.s  named choices and independent readings of a value} //
std/core.s.
0 \\( _mixture.s~ 1 \\= \\) <-?
0 \\( 1 _mixture.s#

{A mixture is an ordinary list of three quotations. No quotation runs here.} //
{4 \\( :name@ :no@ :yes@ :test@
  {} {~:name~} \\/l
  {~:test~} {~:yes~} {~:no~} {~:name~} \\l
\\)} 'mix' ><

{Expose the decision as material. Fail on a missing or malformed triple.} //
{1 \\( :name@
  1 0 drop? nip! :prior@
  {~:name~} :size \\#l {~:size~} 3 \\== :invalid-mixture@!
  {~:name~} 0 :test \\[l]
  {~:name~} 1 :yes \\[l]
  {~:name~} 2 :no \\[l]
  {~:prior~} 1 \\==
  {~:test~} {~:yes~} {~:no~}
\\)} 'non' ><
{:dest@ non {~:dest~} mix} 'clone' ><

{Evaluate the predicate on a copy and choose one quotation before running it.} //
{4 \\( :no@ :yes@ :test@
  dup 1 \\( {~:test~} \\~ \\// \\)
  {~:yes~} {~:no~} if
\\)} '_choose' ><
{non _choose} 'decide' ><
{non swap _choose} 'residue' ><
{:other@ non rot drop {~:other~} rot rot _choose} 'heresy' ><

{Lane-local writes stay in their lane. External effects are still real.} //
{2 \\( \u27EAdrop\xA6\\~\u27EB \u2A1D \\// collect \\)} 'unilateral' ><
{non rot drop 3 \\( \u27EAdrop\xA6nip\u27EB \\~ \u2A1D \\// collect \\)} 'dualize' ><
{:read@ dualize 2 \\( {~:read~} \\~ \\)} 'according' ><
{dualize sub} 'difference' ><
{difference abs} 'discrepancy' ><
{dualize eq 1 0 drop? nip!} 'coincide' ><

\\)
`,"std/modules.s":`{std/modules.s  A file advertises its public calls on an empty request.
 The caller installs only the names it selects, for one quotation.} //
std/text.s.
0 frame modules.loaded~ 1 = endframe <-?
0 frame 1 modules.loaded#

{2 frame squish :public@ :request@
    {~:request~} {} same
    {~:public~} {~:request~}
    {drop no}
    {:name@ :public@
     { ~:public~ } { ~:name~ } has
     {~:name~} {unknown export} drop? nip!} if
 endframe} 'exports' ><

{A declarative module presents a literal export list and a delayed
 implementation. Discovery only captures the quotation. A selected
 call receives its own action and frame.} //
{module.implementation@ 1 module.declared@ exports
 {{~module.implementation~} call} when} 'module' ><

{Check each token before it can enter a script. Paths also allow a slash.
 The private declaration checks reserved names and active spellings.} //
{module.letters n~ :letter [l]
 {~module.alphabet~} {~:letter~} has
 {invalid module name} module.error@! //} module.letter$

{2 frame module.alphabet@ :name@ {~:name~} {} same
    {invalid module name} module.error@? //
    {~:name~} module.letters {} /l  module.letters :length #l
    :length~ module.letter &&&
 endframe} 'module.check' ><

{ {~module.error~} {} differ <-?
 module.names n~ :word [l]
 {~:word~} {~module.symbols~} module.check
 { ~module.seen~ } { ~:word~ } has
 {duplicate module name} module.error@? //
 {~module.seen~ ~:word~} module.seen@} module.name$

{1 frame {} module.seen@ :names@ {~:names~} {} same
    {empty module list} module.error@? //
    {~:names~} module.names /l  module.names :count #l  :count~ module.name &&&
 endframe} 'module.list' ><

{ {~module.error~} {} differ <-?
 module.names n~ :word [l]
 { ~module.public~ } { ~:word~ } has
 {unknown export} module.error@! //
 {~:word~} quote
 module.declared~ 1 eq
   {{ } cat {~module.implementation~} quote cat { call} cat}
   {{ ~module.path~..} cat} if
 quote { ~:word~$} cat module.bindings l} module.bind$

{1 frame module.path@ 0 module.declared@ {} module.implementation@
    {} {~module.path~..} call squish dup module.list
    {~module.error~} {} same {yes} {drop {~module.error~} no} if
 endframe} 'module.open' ><

{3 frame :body@ squish :selection@ module.public@
    {~:selection~} module.list
    module.bindings l-  module.names :count #l  :count~ module.bind &&&
    module.bindings :definitions l/
    {~module.error~} {} same
    {\u27E8~:selection~\u27E9private 0 frame ~:definitions~ endframe ~:body~} {~module.error~} drop? nip!
 endframe} 'module.select' ><

{1 frame :path@
    {} module.error@
    {abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-.} module.symbols@
    {~:path~} {~module.symbols~/} module.check
    {~module.error~} {} same
    {~:path~} {module.open} {drop {~module.error~} no} if
 endframe} 'module.file' ><

{3 frame :body@ :selection@ :path@
    {~:path~} module.file
    {~:selection~} {~:body~} {module.select} {drop drop no} if
    0 frame {} module.implementation@ endframe
 endframe} 'module.link' ><

{module.link call?} 'using' ><
endframe
`,"std/money.s":`{std/money.s  Signed minor units for one currency with two decimal places.
 Supply quoted decimal text at the boundary. Errors propagate as money-error.
 Limit magnitude to 15 minor digits so even a sum of two inputs stays exact.} //
0 \\( _money.s~ 1 \\= \\) <-?
0 \\( 1 _money.s#
std/text.s.

{1 _mbad#} '_mreject' ><
{_mi~ 0 ne {_mreject} when -1 _msign#} '_mminus' ><
{_mi~ 0 eq {_mreject} when _mwhole~ 0 eq {_mreject} when
 _mpoint~ 0 ne {_mreject} when 1 _mpoint#} '_mdot' ><
{0 \\( {0 0 1 1 2 2 3 3 4 4 5 5 6 6 7 7 8 8 9 9} {~_mchar~} -1 \\?) _mdigit# \\)
 _mdigit~ 0 lt {_mreject} when
 _mpoint~ 1 eq {0 \\( _mdec; \\)} {0 \\( _mwhole; \\)} if
 _mval~ 10 mul _mdigit~ add _mval#} '_mnumber' ><
{_mchar@ {~_mchar~} {-} same {_mminus} {{~_mchar~} {.} same {_mdot} {_mnumber} if} if
 0 \\( _mi; \\)} '_mread' ><
{dup abs 999999999999999 gt {drop {money-error}} when} '_mbound' ><
{0 \\( 0 _mi# 0 _mbad# 1 _msign# 0 _mpoint# 0 _mdec# 0 _mwhole# 0 _mval# \\)
 chars {_mread} map
 _mwhole~ 0 eq {_mreject} when
 _mdec~ 2 gt {_mreject} when
 _mpoint~ 1 eq {_mdec~ 0 eq {_mreject} when _mplaces~ 0 eq {_mreject} when} when
 _mbad~ 1 eq {{money-error}} {_mval~ _msign~ mul 10 _mplaces~ _mdec~ sub pow mul _mbound} if} '_mscan' ><
{1 \\( dup len 17 gt {drop {money-error}} {_mscan} if \\)} '_mparse' ><
{0 \\( 2 _mplaces# \\) _mparse} 'moneyparse' ><  {decimal text \u2192 minor units} //
{0 \\( 0 _mplaces# \\) _mparse} '_mminor' ><
{dup {money-error} differ} 'moneyok' ><  {result \u2192 result, ow signals success} //
{_mminor moneyok {
 dup 0 lt {{-}} {{}} if _mprefix@ abs dup 100 mod _mrest@ {~_mrest~} sub 100 div
 {~_mprefix~} swap cat {.} cat {~_mrest~} 10 lt {{0} cat} when {~_mrest~} cat
 } when} 'moneyfmt' ><  {minor units \u2192 decimal text} //
{_mminor swap _mminor swap
 dup {money-error} same {drop drop {money-error}} {
 swap moneyok {swap {~_mop~} call _mbound} {drop drop {money-error}} if
 } if} '_mcalc' ><
{0 \\( {add} _mop@ \\) _mcalc} 'moneyadd' ><  {a b \u2192 a+b in minor units} //
{0 \\( {sub} _mop@ \\) _mcalc} 'moneysub' ><  {a b \u2192 a-b in minor units} //
{0 \\( {mul} _mop@ \\) _mcalc} 'moneytimes' >< {minor units integer quantity \u2192 minor units} //
\\)
`,"std/music.s":`{std/music.s  Equal temperament, timing, stereo and a gated linear envelope.
 All time inputs to one envelope use the same unit.} //
0 \\( _music.s~ 1 \\= \\) <-?
0 \\( 1 _music.s#
std/curve.s.

{12 div 2 swap pow} 'pitchratio' ><  {semitones \u2192 frequency multiplier} //
{69 sub pitchratio 440 mul} 'notehz' ><  {MIDI note \u2192 Hz} //
{20 div 10 swap pow} 'dbgain' ><  {decibels \u2192 amplitude multiplier} //
{dup 0 gt {60 swap div mul yes} {drop drop 0 no} if} 'beatseconds' ><  {beats bpm \u2192 seconds} //
{_musRate@ beatseconds {{~_musRate~} dup 0 gt {mul round yes} {drop drop 0 no} if} when}
 'beatframe' ><  {absolute beat bpm sampleRate \u2192 nearest frame} //
{1 add 0.5 mul saturate _musPan@ 1 {~_musPan~} sub sqrt {~_musPan~} sqrt}
 'pangains' ><  {pan from -1 to 1 \u2192 left and right equal-power gains} //

{_musT@ {~_musT~} {~_musA~} lt
 {{~_musT~} {~_musA~} div}
 {{~_musT~} {~_musA~} sub _musElapsed@
  {~_musElapsed~} {~_musD~} lt
  {1 {~_musS~} {~_musElapsed~} {~_musD~} div lerp}
  {{~_musS~}} if} if} '_musHeld' ><
{0 max _musR@ saturate _musS@ 0 max _musD@ 0 max _musA@ 0 max _musGate@ _musNow@
 {~_musNow~} 0 lt {0}
 {{~_musNow~} {~_musGate~} lt {{~_musNow~} _musHeld}
  {{~_musNow~} {~_musGate~} sub _musOff@
   {~_musOff~} {~_musR~} lt
   {{~_musGate~} _musHeld 1 {~_musOff~} {~_musR~} div sub mul} {0} if} if} if}
 'adsr' ><  {time gateDuration attack decay sustain release \u2192 level} //
\\)
`,"std/noise.s":`{std/noise.s  Reproducible samples for textures, terrain and animation.
 Each sample depends only on its coordinates and seed.} //
0 \\( _noise.s~ 1 \\= \\) <-?
0 \\( 1 _noise.s#
std/curve.s.

{Keep each cube below 2^48 so integer mixing stays exact.} //
{65519 mod dup sq mul 65519 mod} '_noMix' ><
{floor 65519 mod 251 mul 173 add _noKey@
 floor 65519 mod 1031 mul _noY@
 floor 65519 mod {~_noKey~} add _noMix {~_noY~} add 911 add _noMix
 65519 div} 'cellnoise' ><  {x y seed \u2192 repeatable value in [0,1) per square} //

{_noRow@ {~_noLeft~} {~_noRow~} {~_noSeed~} cellnoise
 {~_noRight~} {~_noRow~} {~_noSeed~} cellnoise {~_noU~} lerp} '_noLine' ><
{_noSeed@ floor 1 max _noH@ floor 1 max _noW@
 dup frac smoother _noV@ floor {~_noH~} mod _noTop@
 dup frac smoother _noU@ floor {~_noW~} mod _noLeft@
 {~_noLeft~} inc {~_noW~} mod _noRight@
 {~_noTop~} _noLine {~_noTop~} inc {~_noH~} mod _noLine
 {~_noV~} lerp} 'tilenoise' ><  {x y columns rows seed \u2192 smooth periodic field} //
{_noS@ 65519 65519 {~_noS~} tilenoise} 'noise2' ><  {x y seed \u2192 smooth field} //
{_noS@ 0 {~_noS~} noise2} 'noise1' ><  {time seed \u2192 smooth modulation} //

{_noX~ _noYpos~ _noCols~ _noRows~ _noLayer~ tilenoise
 _noAmp~ mul _noSum~ add _noSum# _noNorm~ _noAmp~ add _noNorm#
 _noAmp~ 0.5 mul _noAmp# _noLayer;
 _noX~ 2 mul _noX# _noYpos~ 2 mul _noYpos#
 _noCols~ 2 mul _noCols# _noRows~ 2 mul _noRows#} _noOctave$
{6 \\( floor 1 12 clamp _noCount@ 1 \\( floor 65519 mod _noLayer# \\)
 1 \\( floor 1 max _noRows# \\) 1 \\( floor 1 max _noCols# \\) 1 \\( _noYpos# \\) _noX#
 1 _noAmp# 0 _noSum# 0 _noNorm#
 _noCount~ _noOctave \\&&& _noSum~ _noNorm~ div \\)} 'tilefbm' ><
{x y columns rows seed octaves \u2192 normalized layers with the same seams} //
{_noStrength@ _noWarpKey@ _noWarpH@ _noWarpW@ _noWarpY@ _noWarpX@
 {~_noWarpX~} {~_noWarpY~} {~_noWarpW~} {~_noWarpH~} {~_noWarpKey~} tilenoise
 2 mul 1 sub {~_noStrength~} mul {~_noWarpX~} add
 {~_noWarpX~} {~_noWarpY~} {~_noWarpW~} {~_noWarpH~} {~_noWarpKey~} inc tilenoise
 2 mul 1 sub {~_noStrength~} mul {~_noWarpY~} add} 'tilewarp' ><
{x y columns rows seed strength \u2192 displaced x y, periodic displacement in cell units} //
{2 mul 1 sub abs 1 swap sub} 'ridge' ><  {fold a unit field into ridges} //
\\)
`,"std/path.s":`{std/path.s  Slash paths. No lexical operation touches the filesystem.} //
std/bytes.s.
0 frame _path.s~ 1 = endframe <-?
0 frame 1 _path.s#

{Keep the host path boundary in bytes, including for Unicode names.} //
{4096} 'path.limit' ><
{1 frame asbytes :encoded@
    {~:encoded~} 00 findbytes -1 {==} check
    {~:encoded~} bytelen path.limit {<<=} check mul
 endframe} 'path.valid' ><
{drop {invalid path or pattern} no} 'path.invalid' ><

{A leading slash anchors the stack. At its root a parent is a no-op.
 A relative path can accumulate any number of unresolved parents.} //
{path.parts :length #l :length~ 0 eq {{~path.prefix~} {} same {{..} path.parts l} when}
 {path.parts -1 :last [l] {~:last~} {..} same
  {{..} path.parts l} {path.parts -l} if} if} 'path.up' ><

{path.input n~ :part [l]
 {~:part~} {} same <-?
 {~:part~} {.} same <-?
 {~:part~} {..} same  {~:part~} {drop path.up} {path.parts l} if} path.step$

{path.parts :joined {/} l/
 {~path.prefix~~:joined~} dup {} same {drop {.}} when yes} 'path.render' ><

{dup {} same {drop {.}} when
 path.input {/} /l  path.parts l-
 path.input 0 :first [l]
 {~:first~} {} same {/} {} drop? nip! path.prefix@
 path.input :count #l  :count~ path.step &&&
 path.render} 'path.normalize' ><

{1 frame dup path.valid {path.normalize} {path.invalid} guard endframe} 'pathclean' ><

{2 frame :tail@ :base@
    {~:base~} path.valid {~:tail~} path.valid mul :valid#
    {~:base~} {~:tail~} :valid~
    { :child@ pathclean :parent@
      {~:child~} asbytes 2f findbytes 0 eq
      {~:child~} {~:parent~/~:child~} drop? nip! path.normalize }
    {drop path.invalid} guard
 endframe} 'pathjoin' ><
{{..} pathjoin} 'pathparent' ><

{1 frame pathclean
    {dup {.} differ {drop {} :name@ path.parts -1 :name [l] {~:name~}} when yes} when
 endframe} 'pathbase' ><

{A dot at the start of a filename belongs to the stem.} //
{dup {.} same {drop {}} when  dup {..} same {drop {}} when
 :name@ {~:name~} path.dots {.} /l
 path.dots :count #l  path.dots 0 :first [l]
 {~:first~} {} same 2 1 drop? nip! :count~ lt
 {~:name~} {drop path.dots -l path.dots :stem {.} l/ {~:stem~} {~$~}}
 {{}} if yes} 'path.suffix' ><
{1 frame pathbase {path.suffix nip}  when endframe} 'pathext'  ><
{1 frame pathbase {path.suffix drop} when endframe} 'pathstem' ><

{Compare components only while both sides still share a prefix.
  An unmatched parent in the base would require knowing the working directory.} //
{n~ path.common~ ne <-?
 path.from n~ :left [l]  path.to n~ :right [l]
 {~:left~} {~:right~} same path.common;?} path.compare$

{path.from n~ path.common~ add :part [l]
 {~:part~} {..} same 1 path.unknown#? //
 {..} path.parts l} path.ascend$

{path.to n~ path.common~ add :part [l]
 {~:part~} path.parts l} path.descend$

{path.from :left #l  path.to :right #l
 0 path.common#  0 path.unknown#
 :left~ :right~ min path.compare &&&
 path.parts l-  {} path.prefix@
 :left~  path.common~ sub path.ascend  &&&
 :right~ path.common~ sub path.descend &&&
 path.unknown~ 1 eq {{unknown parent path} no} {path.render} if} 'path.route' ><

{2 frame :target@ path.normalize drop
    path.parts path.from lcopy  {~path.prefix~} :root@
    {~:target~} path.normalize drop  path.parts path.to lcopy
    {~:root~} {~path.prefix~} same
    {path.route} {{different path roots} no} if
 endframe} 'path.between' ><

{2 frame :target@ :base@
    {~:base~} path.valid {~:target~} path.valid mul :valid#
    {~:base~} {~:target~} :valid~ {path.between} {drop path.invalid} guard
 endframe} 'pathrelative' ><

{A row records which prefixes match. A star keeps the old cell or
 extends the new cell to its left. A literal advances diagonally.
 Use the same recurrence for letters and for whole path components.} //
{0 glob.row l} glob.zero$
{glob.row l-  1 glob.row l  glob.width~ glob.zero &&&} 'glob.start' ><

{glob.row n~ glob.left [l]
 n~ 1 add :column#
 glob.row :column~ glob.above [l]
 {~glob.left~} {~glob.above~} add 0 {>>} check glob.row :column~ l=} glob.extend$

{glob.row 0 glob.diagonal [l]  0 glob.row 0 l=} 'glob.advance' ><
{inc :column@ :value@
 glob.row {~:column~} glob.diagonal [l]
 {~:value~} glob.row {~:column~} l=} 'glob.write' ><

{glob.letters n~ :letter [l]
 {~glob.token~} {?} {=} check
 {~glob.token~} {~:letter~} {=} check add 0 {>>} check
 {~glob.diagonal~} mul n~ glob.write} glob.letter$

{glob.pattern n~ glob.token [l]
 {~glob.token~} {*} {=} check
 {glob.width~ glob.extend &&&}
 {glob.advance glob.width~ glob.letter &&&} guard} glob.character$

{Save the outer row while matching one component character by character.} //
{glob.row glob.saved lcopy
 glob.width~ :width#  {~glob.diagonal~} :diagonal#
 {~glob.part~} glob.letters {} /l  glob.letters glob.width #l
 {~glob.rule~} glob.pattern {} /l  glob.pattern :length #l
 glob.start  :length~ glob.character &&&
 glob.row glob.width~ :matched [l]
 glob.saved glob.row lcopy  :width~ glob.width#  :diagonal~ glob.diagonal@
 {~:matched~}} 'glob.component' ><

{n~ :index#
 {~glob.diagonal~} 0 {==} check {0}
 {glob.parts n~ glob.part [l]
  {~glob.rule~} {~glob.part~} {=} check {1} {glob.component} guard} guard
 :index~ glob.write} glob.segment$

{glob.rules n~ glob.rule [l]
 {~glob.rule~} {**} {=} check
 {glob.width~ glob.extend &&&}
 {glob.advance glob.width~ glob.segment &&&} guard} glob.level$

{1 frame asbytes 2f findbytes 0 {==} check endframe} 'path.absolute' ><
{1 frame :pattern@
    {~:pattern~} path.absolute glob.absolute#
    {~:pattern~} asbytes bytelen inc glob.cost#
    {~:pattern~} glob.rules {/} /l  glob.rules glob.depth #l
 endframe} 'glob.prepare' ><

{1 frame :path@
    {~:path~} glob.parts {/} /l  glob.parts glob.width #l
    glob.start  glob.depth~ glob.level &&&
    glob.row glob.width~ :hit [l]
    {~:path~} path.absolute glob.absolute~ {==} check {~:hit~} mul yes
 endframe} 'glob.test' ><

{2 frame :pattern@ :path@
    {~:path~} path.valid {~:pattern~} path.valid mul :valid#
    {~:path~} {~:pattern~} :valid~
    {glob.prepare glob.test} {drop path.invalid} guard
 endframe} 'pathmatch' ><

{Names are separated by NUL, which cannot occur in a filename.
 Quote individual paths only after the filter has accepted them.} //
{64000000} 'glob.worklimit' ><
{glob.remaining~ 0 lt <-?
 walk.names n~ :name [l]
 {~:name~} asbytes bytelen inc glob.cost~ mul :work#
 glob.remaining~ :work~ sub glob.remaining#
 glob.remaining~ 0 lt <-?
 {~:name~} glob.test 1 eq
 {~:name~} {:quoted json_quote {~:quoted~} walk.hits l} {drop} if} walk.consider$

{:names@ walk.hits l-  glob.worklimit glob.remaining#
 00 astext :separator@
 {~:names~} walk.names {~:separator~} /l
 walk.names :count #l  :count~ walk.consider &&&
 glob.remaining~ 0 lt
 {{glob work limit} no}
 {walk.hits :items {,} l/ {[~:items~]} yes} if} 'walk.filter' ><

{1 frame :names fs_names {~:names~} endframe} 'walk.namesof' ><
{2 frame :pattern@ :root@
    {~:root~} path.valid {~:pattern~} path.valid mul :valid#
    {~:root~} {~:pattern~} :valid~
    {glob.prepare walk.namesof
     {dup {} same {drop {[]} yes} {walk.filter} if} when}
    {drop path.invalid} guard
 endframe} 'walkfiles' ><
endframe
`,"std/quat.s":`{std/quat.s  Right-handed rotations. Vector part first, scalar last.} //
0 \\( _quat.s~ 1 \\= \\) <-?
0 \\( 1 _quat.s#
std/vec3.s.
std/curve.s.

{0 0 0 1} 'qidentity' ><
{_qrw@ _qrz@ _qry@ _qrx@} '_qread' ><
{{~_qrx~} {~_qry~} {~_qrz~}} '_qxyz' ><
{_qxyz {~_qrw~}} '_qget' ><
{_qread _qget _qget} 'qdup' ><
{_qread _qxyz -1 v3scale {~_qrw~}} 'qconj' ><
{_qread _qxyz v3len2 {~_qrw~} sq add sqrt _qlen@
 {~_qlen~} 0 eq {qidentity}
 {_qxyz 1 {~_qlen~} div v3scale {~_qrw~} {~_qlen~} div} if} 'qunit' ><

{Compose a b by applying b first.} //
{_qbw@ _qbz@ _qby@ _qbx@} '_qbload' ><
{{~_qbx~} {~_qby~} {~_qbz~}} '_qbvec' ><
{_qbload _qread _qxyz _qbvec v3dot {~_qrw~} {~_qbw~} mul add} 'qdot' ><
{_qbload _qread _qxyz _qbvec v3cross
 _qxyz {~_qbw~} v3scale v3add _qbvec {~_qrw~} v3scale v3add
 {~_qrw~} {~_qbw~} mul _qxyz _qbvec v3dot sub} 'qmul' ><

{Half angle in radians after wrapping to one turn. Evaluate sine and
 cosine on the reduced interval by Horner's rule.} //
{2.8114572543455206e-15
 {~_qt2~} mul -7.647163731819816e-13 add
 {~_qt2~} mul 1.6059043836821613e-10 add
 {~_qt2~} mul -2.505210838544172e-08 add
 {~_qt2~} mul 2.7557319223985893e-06 add
 {~_qt2~} mul -0.0001984126984126984 add
 {~_qt2~} mul 0.008333333333333333 add
 {~_qt2~} mul -0.16666666666666666 add
 {~_qt2~} mul 1.0 add {~_qtheta~} mul} '_qsin' ><
{4.779477332387385e-14
 {~_qt2~} mul -1.1470745597729725e-11 add
 {~_qt2~} mul 2.08767569878681e-09 add
 {~_qt2~} mul -2.755731922398589e-07 add
 {~_qt2~} mul 2.48015873015873e-05 add
 {~_qt2~} mul -0.001388888888888889 add
 {~_qt2~} mul 0.041666666666666664 add
 {~_qt2~} mul -0.5 add
 {~_qt2~} mul 1.0 add} '_qcos' ><
{wrapturn pi mul _qtheta@ {~_qtheta~} sq _qt2@
 v3unit v3dup v3len2 0 eq {drop drop drop qidentity}
 {_qsin v3scale _qcos qunit} if} 'qturn' ><

{Shortest rotation between directions. At opposite poles choose a
 perpendicular by crossing with a basis away from the input axis.} //
{{~_qax~} {~_qay~} {~_qaz~}} '_qavec' ><
{v3unit _qbz@ _qby@ _qbx@ v3unit _qaz@ _qay@ _qax@
 _qavec _qbvec v3cross _qavec _qbvec v3dot inc _qscalar@
 {~_qscalar~} 0.5 lt {_qavec _qbvec v3add v3len2 0.5 mul _qscalar@} when
 v3dup v3len2 0 eq {{~_qscalar~} 0.5 lt} when
 {drop drop drop _qavec {~_qax~} sq 0.5 lt {1 0 0} {0 1 0} if v3cross 0}
 {{~_qscalar~}} if qunit} 'qbetween' ><

{Normalized linear blend on the shorter arc.} //
{0 1 clamp _qmix@ qunit _qbload qunit _qread
 _qxyz _qbvec v3dot {~_qrw~} {~_qbw~} mul add 0 lt
 {{~_qmix~} neg} {{~_qmix~}} if _qright@
 1 {~_qmix~} sub _qleft@
 _qxyz {~_qleft~} v3scale _qbvec {~_qright~} v3scale v3add
 {~_qrw~} {~_qleft~} mul {~_qbw~} {~_qright~} mul add qunit} 'qnlerp' ><

{point quaternion \u2192 rotated point. qrotateunit assumes unit length.} //
{_qread v3dup _qxyz v3cross -2 v3scale v3dup _qxyz v3cross -1 v3scale
 _qcz@ _qcy@ _qcx@ {~_qrw~} v3scale v3add
 {~_qcx~} {~_qcy~} {~_qcz~} v3add} 'qrotateunit' ><
{qunit qrotateunit} 'qrotate' ><
{point translation quaternion \u2192 point in the destination frame.} //
{_qread _qtz@ _qty@ _qtx@ _qget qrotate
 {~_qtx~} {~_qty~} {~_qtz~} v3add} 'qtransform' ><
{_qread v3sub _qget qconj qrotate} 'quntransform' ><
\\)
`,"std/sequence.s":`{std/sequence.s  Modular rhythms and scale degrees. Steps start at zero.} //
0 \\( _sequence.s~ 1 \\= \\) <-?
0 \\( 1 _sequence.s#
std/math.s.

{4 \\( floor _seqShift@ floor 1 max _seqN@ floor 0 _seqN~ clamp _seqK@
 floor _seqShift~ sub _seqN~ mod _seqK~ mul _seqN~ mod _seqK~ lt
 {1} {0} if \\)} 'pulseat' ><  {step pulses steps rotation \u2192 1 for a hit, else 0} //
{3 \\( floor _seqBy@ floor 1 max _seqSize@
 floor _seqBy~ mul _seqSize~ mod \\)} 'cyclestep' ><  {step size stride \u2192 wrapped index} //
{3 \\( -1 1 clamp _seqSwing@ 0 max _seqSpan@ floor _seqIndex@
 _seqIndex~ 2 mod _seqSwing~ mul _seqIndex~ add _seqSpan~ mul \\)} 'swingbeat' ><
{step beatsPerStep swing \u2192 absolute beat, odd steps delayed by positive swing} //
{3 \\( _seqNotes@ _seqRoot@ floor _seqDegree@
 {~_seqNotes~} _seqLen \\#l
 _seqLen~ 0 gt
 {{~_seqNotes~} _seqDegree~ _seqLen~ mod _seqOffset \\[l]
  _seqDegree~ _seqLen~ div floor 12 mul _seqRoot~ add _seqOffset~ add yes}
 {0 no} if \\)} 'scalenote' ><  {degree root list \u2192 MIDI note, ow clear for an empty scale} //
\\)
`,"std/sh.s":`{std/sh.s  pipelines over lines of text: the line holds one value per text line, |> is a separator you can read along} //
0 \\( _sh.s~ 1 \\= \\) <-?
0 \\(  1 _sh.s#
std/text.s.

{}                                                  '|>' ><     {: separator, does nothing} //
{}                                                  '~>' ><     {: the same separator after a script body turns | into ~} //
{_p@ 0 \\( {~_p~} _fc \\r \\) {~_fc~} lines}          'cat' ><    {path \u2192 line\u2026} //
{_c@ 0 \\( {~_c~} \\< \\) {~r~} lines}                 'sh' ><     {command \u2192 its output lines} //
{_g@ {~_lb~~_g~~_rb~ has} filter}                   'grep' ><   {line\u2026 text \u2192 lines that contain text} //
{_g@ {~_lb~~_g~~_rb~ has not} filter}               'grepv' ><  {line\u2026 text \u2192 lines that do not} //
{_sn@ _so@ {~_lb~~_so~~_rb~ ~_lb~~_sn~~_rb~ subst} map}   'sed' ><  {line\u2026 old new \u2192 each line with old as new} //
{take}                                              'head' ><   {line\u2026 n \u2192 first n} //
{_n@ {~_n~} \\( _tl gather \\) \\// _tl spill}         'tail' ><   {line\u2026 n \u2192 last n} //
{count}                                             'wc' ><     {line\u2026 \u2192 how many} //
{0 \\( {} _uprev\` \\) {_ux@ {~_ux~} {~_uprev~} \\!= {~_ux~} _uprev\`} filter}   'uniq' ><  {line\u2026 \u2192 without repeats next to each other} //
{0 \\( 0 _nln# \\) {_nx@ 0 \\( _nln; \\) {~_nln~  ~_nx~}} map}                  'nl' ><    {line\u2026 \u2192 numbered lines} //
{{upper} map}                                       'shout' ><  {line\u2026 \u2192 each in capitals} //
{\\## _d@ 0 \\( {~_d~} 0 \\== \\) \\<-? _sh gather 0 \\( _sh _o {~_nl~} \\l/ {~_o~~_nl~} \\>_ \\)}                        'put' ><   {line\u2026 \u2192 : print one per line} //
{_p@ _sh gather 0 \\( _sh _o {~_nl~} \\l/ {~_p~} {~_o~~_nl~} \\w \\)}              '>file' ><  {line\u2026 path \u2192 : write them to path} //
{_p@ _sh gather 0 \\( _sh _o {~_nl~} \\l/ {~_p~} {~_o~~_nl~} \\+w \\)}             '>>file' >< {line\u2026 path \u2192 : append them to path} //

\\)
`,"std/stats.s":`{std/stats.s  Streaming numeric summaries using Welford's update.
 Keep a scaled sum of squares for RMS. No sample history is retained.} //
0 \\( _stats.s~ 1 \\= \\) <-?
0 \\( 1 _stats.s#
std/math.s.

{0 \\( 0 _statn# 0 _statlo# 0 _stathi# 0 _statmean# 0 _statm2#
 0 _statpeak# 0 _statsq# \\)} 'statsreset' ><
statsreset
{_statx~ abs _statmag#
 _statmag~ _statpeak~ gt
 {_statpeak~ _statmag~ div sq _statsq~ mul inc _statsq# _statmag~ _statpeak#}
 {_statmag~ 0 gt {_statmag~ _statpeak~ div sq _statsq~ add _statsq#} when} if} '_statpower' ><
{_statn~ 0 eq {_statx~ _statlo# _statx~ _stathi#}
 {_statx~ _statlo~ lt {_statx~ _statlo#} when
  _statx~ _stathi~ gt {_statx~ _stathi#} when} if
 _statn; _statx~ _statmean~ sub _statdelta#
 _statdelta~ _statn~ div _statmean~ add _statmean#
 _statx~ _statmean~ sub _statdelta~ mul _statm2~ add _statm2#
 _statpower} '_statupdate' ><
{1 \\( _statx# _statupdate \\)} 'statsadd' ><
{{~_statlist~} n~ _statv \\[l] _statv~ _statx# _statupdate} _statstep$
{1 \\( _statlist@ {~_statlist~} _statlen \\#l _statlen~ _statstep \\&&& \\)} 'statsappend' ><
{_statn~} 'statscount' ><
{0 \\( _statn~ _statlo~ _statmean~ _stathi~ _statn~ 0 gt \\)} 'statssummary' ><
{statsreset statsappend statssummary} 'lstats' ><
{_statline gather _statline lstats 0 \\( _statline \\l- \\)} 'stats' ><
{0 \\( _statn~ 0 gt {_statm2~ _statn~ div} {0} if _statn~ 0 gt \\)} 'variance' ><
{0 \\( _statn~ 1 gt {_statm2~ _statn~ dec div} {0} if _statn~ 1 gt \\)} 'samplevariance' ><
{0 \\( variance 0 max sqrt _statn~ 0 gt \\)} 'stddev' ><
{0 \\( _statn~ 0 gt {_statsq~ _statn~ div sqrt _statpeak~ mul} {0} if _statn~ 0 gt \\)} 'rms' ><
{0 \\( _statpeak~ _statn~ 0 gt \\)} 'peak' ><
\\)
`,"std/streams.s":`{Sequential ZIP and gzip reads. Each call returns a hex window or
 a diagnostic. Only successful empty output certifies the whole stream.} //
std/inflate.s.
0 frame _streams.s~ 1 = endframe <-?
0 frame 1 _streams.s#
{64 1024 mul 1024 mul} 'archivebudget' ><
{call-stream-open} inflate.error@
{inflate.ok {{} yes} {{~inflate.error~} no} if} 'inflate.status' ><

{Gzip optional fields occur in extra, filename, comment and CRC order.} //
{1 frame :flag@ gzip.flags~ :flag~ 2 mul mod :flag~ ge endframe} 'gzip.has' ><
{ inflate.ok not <-? //
  8 inflate.bits 0 eq <-? //
  gzip.skipString.. } gzip.skipString$
{ inflate.at~ gzip.headerStart~ sub gzip.headerBytes#
  {~inflate.path~} gzip.headerStart~ gzip.headerBytes~ readbytes
  {crc32 65536 mod gzip.headerCRC#
   16 inflate.bits gzip.headerCRC~ ne {{bad-header-crc} inflate.stop} when}
  {inflate.stop} if } gzip.checkHeader$
{ inflate.member inflate.at~ gzip.headerStart#
  16 inflate.bits 35615 ne {{bad-gzip-magic} inflate.stop} when
  8 inflate.bits 8 ne {{bad-gzip-method} inflate.stop} when
  8 inflate.bits gzip.flags#
  gzip.flags~ 32 ge {{reserved-gzip-flags} inflate.stop} when
  inflate.ok not <-? //
  6 inflate.at~ add inflate.at#   {timestamp, extra flags and OS} //
  4 gzip.has {16 inflate.bits inflate.at~ add inflate.at#} when
  8 gzip.has {gzip.skipString.} when
  16 gzip.has {gzip.skipString.} when
  2 gzip.has {gzip.checkHeader.} when
  inflate.at~ 8 add inflate.end~ gt {{truncated-gzip} inflate.stop} when } gzip.begin$
{A stream limits expansion. A whole-file read also limits the
 compressed extent before the first header is read.} //
{3 frame gzip.inputLimit@ inflate.budget@ gzip.path@
   {Reset the decoder even if the extent probe fails. A failed
    open must never expose the previous member's cursor or history.} //
   {} gzip.problem@
   {~gzip.path~} byteextent {gzip.size@} {gzip.problem@ 0 gzip.size@} if
   {~gzip.path~} 0 {~gzip.size~} {~inflate.budget~} inflate.open
   {gzip} inflate.mode@
   {~gzip.problem~} {} differ {{~gzip.problem~} inflate.stop} when
   {~gzip.size~} 4294967295 eq {{file-too-large} inflate.stop} when
   {~gzip.size~} {~gzip.inputLimit~} gt {{archive input exceeds budget} inflate.stop} when
   inflate.ok {gzip.begin.} when clear
   inflate.status
 endframe} 'gzip.open' ><
{4294967295 gzip.open} 'gzipstream' ><
{dup gzip.open}        'gzip.fileopen' ><

{ inflate.align
  32 inflate.bits inflate.crc~ ne {{bad-crc} inflate.stop} when
  32 inflate.bits inflate.written~ ne {{bad-size} inflate.stop} when
  inflate.ok not <-? //
  inflate.at~ inflate.end~ lt gzip.begin.? // } gzip.finish$
{ inflate.at~ inflate.end~ ne {{bad-extent} inflate.stop} when
  inflate.written~ inflate.expectedSize~ ne {{bad-size} inflate.stop} when
  inflate.crc~ le32 {~inflate.expectedCRC~} differ {{bad-crc} inflate.stop} when } inflate.finishZip$

{One pass advances a block, checks its trailer and prepares the
 next member. Whole reads and single-window reads share the pass.} //
{ {~inflate.mode~} {gzip} same {gzip.finish.} {inflate.finishZip.} if } inflate.finish$
{ inflate.step. inflate.ok not <-? //
  inflate.done~ 1 eq inflate.finish.? // } inflate.advance$
{ inflate.ok not <-? //
  inflate.done~ 1 eq <-? //
  inflate.advance.
  inflate.usedOut~ 0 gt <-? //
  inflate.next.. } inflate.next$
{0 frame {} inflate.out@ inflate.next.
    inflate.ok {{~inflate.out~} yes} {{~inflate.error~} no} if
 endframe} 'inflatechunk' ><

{Keep windows private until the last trailer passes. An empty
 member can be followed by more data, so check the done flag.} //
{ inflate.ok not <-? //
  inflate.done~ 1 eq <-? //
  inflate.advance.
  inflate.usedOut~ 0 gt {~inflate.out~} inflate.windows l? //
  inflate.collect.. } inflate.collect$
{0 frame inflate.windows l- inflate.collect. clear
    inflate.ok
      {inflate.windows inflate.joined {} l/ inflate.windows l- {~inflate.joined~} {} inflate.joined@ yes}
      {inflate.windows l- {~inflate.error~} no} if
 endframe} 'inflateall' ><
endframe
`,"std/sys.s":`{std/sys.s  System queries preserve the line and append one number.
 Compare monotonic readings only by subtraction. Its origin is platform specific.} //
0 \\( _sys.s~ 1 \\= \\) <-?
0 \\( 1 _sys.s#
std/core.s.

{0 \\( \\sys_unix =~ \\)}       'unixnow' ><   {\u2192 Unix seconds, rounded down} //
{0 \\( \\sys_unix_ms =~ \\)}    'unixms' ><    {\u2192 Unix milliseconds, rounded down} //
{0 \\( \\sys_mono_ms =~ \\)}    'monoms' ><    {\u2192 monotonic milliseconds} //
{0 \\( \\sys_pid =~ \\)}        'processid' >< {\u2192 process ID, zero in a browser} //
{1 \\( \\>_ \\)}                 'syswrite' ><  {text \u2192 write without framing} //
{0 \\( \\<_ {~_~} \\)}           'sysread' ><   {\u2192 one input line, eof~ holds status} //
{1 \\( _sysfile \\r {~_sysfile~} \\)} 'sysload' ><   {path \u2192 text} //
{2 \\( \\w \\)}                  'sysstore' ><  {path text \u2192 write or replace a file} //
{2 \\( \\+w \\)}                 'sysappend' >< {path text \u2192 append to a file} //
{2 \\( \\mv \\)}                 'sysmove' ><   {source destination \u2192 move a file} //
{1 \\( \\<-- \\)}                'sysexit' ><   {status \u2192 terminate} //
\\)
`,"std/tar.s":`{POSIX ustar regular files. Fixed mode 0644, owner zero, Unix epoch.
 The header checksum includes eight spaces in the checksum field.} //
std/entries.s.
std/gzip.s.
0 frame _tar.s~ 1 = endframe <-?
0 frame 1 _tar.s#

{100} 'tar.nameWidth' ><
{155} 'tar.prefixWidth' ><
{2020202020202020} 'tar.blankCheck' ><
{7573746172003030} 'tar.signature' ><

{0 frame {} tar.problem@ 0 tar.entries# 0 tar.total# tar.names l- tar.blocks l- yes endframe} 'tarnew' ><
{0 frame tar.entries~ endframe} 'tarcount' ><
{0 frame {~tar.problem~} endframe} 'tarerror' ><
{{~tar.problem~} {} same} 'tar.ready' ><
{tar.names n~ tar.previous [l]
 {~tar.previous~} {~tar.name~} entrycheck {drop} {tar.problem@} if} tar.compare$
{tar.quotient~ 8 mod tar.remainder# tar.quotient~ tar.remainder~ sub 8 div tar.quotient#
 {~tar.remainder~~tar.digits~} tar.digits@} tar.prepend$
{2 frame tar.width@ tar.quotient# {} tar.digits@ {~tar.width~} tar.prepend &&&
 {~tar.digits~} asbytes endframe} 'tar.encode' ><
{tar.histogram tar.index~ tar.byte [l] tar.index; tar.histogram tar.index~ tar.frequency [l] tar.index;
 {~tar.byte~} {~tar.frequency~} mul tar.sum~ add tar.sum#} tar.accumulate$
{1 frame bytehist tar.pairs@
 {~tar.pairs~} tar.histogram /l tar.histogram tar.cells #l 0 tar.index# 0 tar.sum#
 {~tar.cells~} 2 div tar.accumulate &&& tar.sum~ endframe} 'tar.checksum' ><
{A slash can separate the prefix and leaf only if both fields fit.
 Search from the first byte that leaves at most 100 bytes after it.} //
{tar.nameLength~ tar.nameWidth sub dec tar.firstSlash#
 {~tar.name~} tar.firstSlash~ tar.nameWidth inc bytepart 2f findbytes tar.distance#
 tar.distance~ 0 lt {{name-too-long} tar.problem@} when
 tar.firstSlash~ tar.distance~ add tar.cut#
 tar.cut~ tar.prefixWidth gt {{name-too-long} tar.problem@} when
 tar.ready
 {{~tar.name~} 0 tar.cut~ bytepart tar.prefix@
  {~tar.name~} tar.cut~ inc tar.nameLength~ tar.cut~ sub dec bytepart tar.leaf@} when} 'tar.split' ><

{{~tar.name~} bytelen tar.nameLength#
 tar.nameLength~ tar.nameWidth gt
 {tar.nameLength~ tar.prefixWidth tar.nameWidth add inc gt
  {{name-too-long} tar.problem@} {tar.split} if}
 {{} tar.prefix@ {~tar.name~} tar.leaf@} if} 'tar.layout' ><

{Encode mode, uid, gid, size and timestamp as NUL-terminated octal.} //
{0 frame
    {~tar.leaf~} tar.nameWidth padbytes :name@
    {0000644} asbytes :mode@  {0000000} asbytes :owner@
    tar.size~ 11 tar.encode :size@  {00000000000} asbytes :epoch@
    {~:name~~:mode~00~:owner~00~:owner~00~:size~00~:epoch~00} :before@

    {0} asbytes 101 padbytes :regular@
    tar.signature :signature@
    {~:regular~~:signature~} 189 padbytes :metadata@
    {~:metadata~~tar.prefix~} 356 padbytes :after@
    tar.blankCheck :spaces@
    {~:before~~:spaces~~:after~} tar.checksum 6 tar.encode :check@
    {~:before~~:check~0020~:after~} tar.blocks l
 endframe
 {~tar.data~} tar.padded~ padbytes tar.blocks l
 {~tar.name~} tar.names l tar.entries; tar.nextSize~ tar.total#} 'tar.record' ><
{2 frame tar.data@ tar.filename@
 tar.ready {{~tar.filename~} entryname {tar.name@} {tar.problem@} if} when
 tar.ready {tar.layout} when
 tar.ready {tar.entries~ tar.compare &&&} when
 tar.ready {{~tar.data~} bytelen {tar.size#} {drop {invalid-hex} tar.problem@} if} when
 tar.ready {tar.size~ tar.round tar.padded#
  tar.total~ 512 add tar.padded~ add tar.nextSize#
  tar.nextSize~ 1024 add bytecapacity gt {{archive-too-large} tar.problem@} {tar.record} if} when
 {} tar.data@ tar.ready endframe} 'taradd' ><
{asbytes taradd} 'tartext' ><
{2 frame tar.source@ tar.entry@ tar.ready {{~tar.source~} 0 0 readbytes
 {tar.content@ {~tar.entry~} {~tar.content~} taradd {} tar.content@}
 {tar.problem@} if} when tar.ready endframe} 'tarfile' ><
{0 frame tar.ready {tar.blocks tar.joined {} l/ {~tar.joined~} tar.total~ 1024 add padbytes {} tar.joined@}
 {{} no} if endframe} 'tarbytes' ><
{tarbytes {gzipbytes} when} 'tgzbytes' ><
{tar.output@ tar.ready {{~tar.destination~} {-} {~tar.output~} publishbytes {drop} {tar.problem@} if}
 {} if {} tar.output@ tar.ready} 'tar.write' ><
{1 frame tar.destination@ tarbytes tar.write endframe} 'tarsave' ><
{1 frame tar.destination@ tar.ready {tgzbytes {tar.write} {tar.problem@ no} if} when endframe} 'tgzsave' ><

{Read regular ustar files one header at a time. The cursor is independent
 of the builder. A successful empty name marks two zero blocks.} //
{512} 'tar.block' ><
{1 frame :size@
    {~:size~} tar.block {~:size~} tar.block mod sub tar.block mod add
 endframe} 'tar.round' ><
{{~tar.failure~} {} same} 'tar.valid' ><
{2 frame :length@ :start@
    {~tar.header~} {~:start~} {~:length~} bytepart
 endframe} 'tar.field' ><

{An octal field may have leading spaces and trailing spaces or NULs.
 Reject non-octal digits and digits following a terminator.} //
{tar.valid not <-?
 {~tar.number~} n~ 1 bytepart levalue tar.ascii#
 tar.ascii~ 32 eq {tar.started~ 1 eq {1 tar.ended#} when} when
 tar.ascii~ 32 eq <-?
 tar.ascii~ 0 eq {1 tar.ended#} when
 tar.ascii~ 0 eq <-?
 tar.ascii~ 48 {>>=} check tar.ascii~ 55 {<<=} check mul
 tar.ended~ 0 {==} check mul
 {1 tar.started# tar.value~ 8 mul tar.ascii~ 48 sub add tar.value#}
 {{invalid-octal} tar.failure@} guard} tar.digit$

{1 frame tar.number@
    0 tar.started# 0 tar.ended# 0 tar.value#
    {~tar.number~} bytelen tar.digit &&&
    tar.started~ 0 eq {{invalid-octal} tar.failure@} when
    tar.value~
 endframe} 'tar.octal' ><

{148 8 tar.field tar.octal tar.expected#
 0 148 tar.field :before@ 156 356 tar.field :after@
 tar.blankCheck :spaces@
 {~:before~~:spaces~~:after~} tar.checksum
 tar.expected~ ne {{bad-checksum} tar.failure@} when} 'tar.verify' ><

{1 frame :field@
    {~:field~} 00 findbytes :end#
    {~:field~} 0 :end~ :end~ 0 lt {drop drop} {bytepart} if
 endframe} 'tar.trim' ><

{A local PAX header describes just the following entry. Record
 lengths include their decimal prefix, one space and the final LF.
 Parse lengths in bytes and decode text only after slicing.} //
{65535} 'tar.paxLimit' ><
{{invalid-pax} tar.failure@} 'tar.badPax' ><
{tar.valid not <-?
 {~tar.record~} n~ 1 bytepart levalue tar.paxDigit#
 {~tar.paxDigit~} 48 lt {tar.badPax} when
 {~tar.paxDigit~} 57 gt {tar.badPax} when
 tar.valid {{~tar.recordSize~} 10 mul {~tar.paxDigit~} add 48 sub tar.recordSize#} when} tar.decimal$

{ {~tar.key~} {path} same {1 tar.hasPath# {~tar.valueBytes~} tar.override@} when
  {~tar.key~} {path} same <-? //
  {~tar.key~} {mtime} same <-? //
  {~tar.key~} {atime} same <-? //
  {~tar.key~} {ctime} same <-? //
  {~tar.key~} {uid} same <-? //
  {~tar.key~} {gid} same <-? //
  {~tar.key~} {uname} same <-? //
  {~tar.key~} {gname} same <-? //
  tar.badPax } tar.attribute$
{ tar.valid not <-?
  {~tar.consumed~} {~tar.length~} eq <-? //
  {~tar.length~} {~tar.consumed~} sub tar.available#
  {~tar.pax~} {~tar.consumed~} {~tar.available~} 6 min bytepart tar.record@
  {~tar.record~} 20 findbytes tar.digitsCount#
  {~tar.digitsCount~} 1 lt {tar.badPax} when
  tar.valid not <-?
  0 tar.recordSize# {~tar.digitsCount~} tar.decimal &&&
  {~tar.recordSize~} {~tar.digitsCount~} 4 add lt {tar.badPax} when
  {~tar.recordSize~} {~tar.available~} gt {tar.badPax} when
  tar.valid not <-?
  {~tar.consumed~} {~tar.digitsCount~} add inc tar.keyStart#
  {~tar.consumed~} {~tar.recordSize~} add tar.consumed#
  {~tar.pax~} {~tar.consumed~} dec 1 bytepart 0a differ {tar.badPax} when
  {~tar.consumed~} {~tar.keyStart~} sub dec tar.pairSize#
  {~tar.pax~} {~tar.keyStart~} {~tar.pairSize~} bytepart tar.pair@
  {~tar.pair~} 3d findbytes tar.separator#
  {~tar.separator~} 1 lt {tar.badPax} when
  tar.valid not <-?
  {~tar.pair~} 0 {~tar.separator~} bytepart astext {tar.key@} {drop tar.badPax} if
  {~tar.pair~} {~tar.separator~} inc {~tar.pairSize~} {~tar.separator~} sub dec bytepart tar.valueBytes@
  {~tar.valueBytes~} astext {drop} {drop tar.badPax} if
  tar.valid {tar.attribute.} when
  tar.records.. } tar.records$
{ {~tar.length~} tar.paxLimit gt {{unsupported-tar} tar.failure@} when
  tar.valid not <-?
  {~tar.length~} 0 gt
    {{~tar.path~} {~tar.payload~} {~tar.length~} readbytes
      {tar.pax@ 0 tar.consumed# tar.records.} {tar.failure@} if} when
  tar.valid not <-?
  {~tar.payload~} {~tar.length~} add tar.paxPaddingStart#
  {~tar.position~} {~tar.paxPaddingStart~} sub tar.paxPadding#
  {~tar.paxPadding~} 0 gt
    {{~tar.path~} {~tar.paxPaddingStart~} {~tar.paxPadding~} readbytes
      {{} {~tar.paxPadding~} padbytes differ {tar.badPax} when} {tar.failure@} if} when } tar.extended$

{345 tar.prefixWidth tar.field tar.trim :prefix@
 0 tar.nameWidth tar.field tar.trim :leaf@
 {~:prefix~} {~:leaf~} {~:prefix~} {} same
 {nip} {:leaf@ :prefix@ {~:prefix~2f~:leaf~}} if
 astext {asbytes} {drop {invalid-name} tar.failure@ {}} if
 {~tar.hasPath~} 1 eq {drop {~tar.override~}} when
 {~tar.folder~} entry.validate
   {tar.nameBytes@ {~tar.folder~} 1 eq
      {{~tar.nameBytes~2f}} {{~tar.nameBytes~}} if astext tar.current@}
   {tar.failure@} if} 'tar.filename' ><

{257 8 tar.field tar.signature differ {{unsupported-tar} tar.failure@} when
 156 1 tar.field tar.type@
 tar.valid {124 12 tar.field tar.octal tar.length#} when
 tar.valid {{~tar.payload~} {~tar.length~} tar.round add tar.position#} when} 'tar.metadata' ><
{ 0 tar.folder# {~tar.type~} 35 same {1 tar.folder#} when
  {~tar.folder~} 1 eq
    {{~tar.length~} 0 ne {{invalid member size} tar.failure@} when}
    {{~tar.type~} 30 differ {{~tar.type~} 00 differ
      {{unsupported-type} tar.failure@} when} when} if
  tar.valid {tar.filename} when } tar.member$
{{~tar.path~} {~tar.payload~} tar.block readbytes
 {{~tar.zero~} differ {{missing-end-block} tar.failure@} when}
 {tar.failure@} if} 'tar.end' ><
{ {~tar.path~} {~tar.position~} tar.block readbytes
    {tar.header@ {~tar.position~} tar.block add tar.payload#
     0 tar.atEnd# {~tar.header~} {~tar.zero~} same {1 tar.atEnd#} when
     {~tar.atEnd~} 0 eq {tar.verify tar.valid {tar.metadata} when} when}
    {tar.failure@} if } tar.nextHeader$
{ tar.valid not <-?
  0 tar.hasPath# tar.nextHeader.
  tar.valid not <-?
  {~tar.atEnd~} 1 eq {tar.end} when
  {~tar.atEnd~} 1 eq <-? //
  {~tar.type~} 78 same
    {tar.extended. tar.valid {tar.nextHeader.} when
     tar.valid {{~tar.atEnd~} 1 eq {tar.badPax} when} when} when
  tar.valid {tar.member.} when } tar.select$
{0 frame
    {} tar.current@ 0 tar.length# tar.select.
    tar.valid {{~tar.current~} yes} {{~tar.failure~} no} if
 endframe} 'tarnext' ><

{1 frame tar.path@ 0 tar.position# 0 tar.payload# {} tar.failure@
    {} tar.block padbytes tar.zero@ tarnext
 endframe} 'taropen' ><
{0 frame {~tar.length~} endframe} 'tarsize' ><

{Never pass a zero count to readbytes. Its zero means read to EOF.} //
{2 frame tar.count@ tar.start@
    {~tar.current~} {} differ
    {{~tar.start~} le32 drop { {~tar.count~} le32 drop } when
     {{~tar.start~} {~tar.count~} add {~tar.length~} le
      {{~tar.count~} 0 eq {{} yes}
       {{~tar.path~} {~tar.payload~} {~tar.start~} add {~tar.count~} readbytes} if}
      {{outside-member} no} if}
     {{invalid-range} no} if}
    {{no-current-member} no} if
 endframe} 'tarpart' ><
{call-taropen} tar.failure@ {} tar.current@ 0 tar.length#
tarnew
endframe
`,"std/text.s":`{std/text.s  text: build, split, join, case, search, format} //
0 \\( _text.s~ 1 \\= \\) <-?
0 \\(  1 _text.s#
std/line.s.

'{' _lb\`  '}' _rb\`  {
} _nl\`

{_b@ _a@ {~_a~~_b~}}                                   'cat' ><     {a b \u2192 ab} //
{_cc gather 0 \\( _cc _o {} \\l/ \\) {~_o~}}              'concat' ><  {x\u2026 \u2192 one text, no separators} //
{_cc gather 0 \\( _cc _o \\l/ \\) {~_o~}}                 'glue' ><    {x\u2026 \u2192 one text, single spaces} //
{_j@ _cc gather 0 \\( _cc _o {~_j~} \\l/ \\) {~_o~}}      'joinwith' >< {x\u2026 sep \u2192 one text} //
{_v@ {~_lb~~_v~~_rb~}}                                 'quote' ><   {x \u2192 code that pushes x} //

{_s@ 0 \\( {~_s~} _sp \\/l \\) _sp spill}                 'words' ><   {text \u2192 word\u2026} //
{_s@ 0 \\( {~_s~} _sp {} \\/l \\) _sp spill}              'chars' ><   {text \u2192 char\u2026} //
{_s@ 0 \\( {~_s~} _sp {~_nl~} \\/l _sp -1 _x \\[l] {~_x~} {} \\= _sp? \\-l? \\) _sp spill}   'lines' ><  {text \u2192 line\u2026 : a final newline ends the last line} //
{_j@ _s@ 0 \\( {~_s~} _sp {~_j~} \\/l \\) _sp spill}      'split' ><   {text sep \u2192 part\u2026} //
{1 \\( _L \\#s {~_L~} \\)}                                'len' ><     {text \u2192 characters} //
{1 \\( chars rev concat \\)}                             'reversed' >< {text \u2192 txet} //
{_n@ _s@ 0 \\( {~_s~} quote {~_n~} times concat \\)}     'repeat' ><  {text n \u2192 texttext\u2026} //
{1 \\( words glue \\)}                                   'squish' ><  {text \u2192 single-spaced} //

{_p@ _s@ 0 \\( {~_s~} _hs {~_p~} \\/l _hs _N \\#l {~_N~} 1 \\>> \\)}              'has' ><    {text part \u2192 : ow = text contains part} //
{_r@ _p@ _s@ 0 \\( {~_s~} _hs {~_p~} \\/l _hs _o {~_r~} \\l/ \\) {~_o~}}         'subst' ><  {text old new \u2192 text with every old as new} //
{_p@ _s@ 0 \\( {~_s~} _hs {~_p~} \\/l _hs _N \\#l \\) {~_N~} dec}                 'occurs' >< {text part \u2192 how many times} //

{a 'A' b 'B' c 'C' d 'D' e 'E' f 'F' g 'G' h 'H' i 'I' j 'J' k 'K' l 'L' m 'M' n 'N' o 'O' p 'P' q 'Q' r 'R' s 'S' t 'T' u 'U' v 'V' w 'W' x 'X' y 'Y' z 'Z'} _upt\`
{A 'a' B 'b' C 'c' D 'd' E 'e' F 'f' G 'g' H 'h' I 'i' J 'j' K 'k' L 'l' M 'm' N 'n' O 'o' P 'p' Q 'q' R 'r' S 's' T 't' U 'u' V 'v' W 'w' X 'x' Y 'y' Z 'z'} _lot\`
{{~_ch~}}                                              '_chid' ><
{_ch@ 0 \\( {~_upt~} {~_ch~} '_chid' \\?) \\)}            '_upc' ><
{_ch@ 0 \\( {~_lot~} {~_ch~} '_chid' \\?) \\)}            '_loc' ><
{1 \\( chars {_upc} map concat \\)}                      'upper' ><   {text \u2192 TEXT} //
{1 \\( chars {_loc} map concat \\)}                      'lower' ><   {TEXT \u2192 text} //

{0 \\( _fp _N \\#l {~_FI~} {~_N~} \\<< \\) _format1..?} _format$
{0 \\( {} _y\` _fp {~_FI~} _x \\[l] _fa {~_FI~} _y \\[l] _FI; \\) {~_x~} {~_y~} _format..} _format1$
{_f@ _fa gather 0 \\( {~_f~} _fp {%} \\/l 0 _FI# \\) _format.. concat}       'format' ><  {x\u2026 text \u2192 text with each % filled in order} //
{format \\>_}                                           'printf' ><  {x\u2026 text \u2192 : print it} //
{glue {~_nl~} cat \\>_}                                 'say' ><     {x\u2026 \u2192 : print the line, then a newline} //

{records: name/key is an ordinary variable, name/keys lists the keys in the order they were first set} //
{_dk@ _dn@ {~_lb~~~~_dn~/~_dk~~~~_rb~} \\~}                                      'get' ><   {name key \u2192 value, 404 when unset} //
{_dv@ _dk@ _dn@ 0 \\( {~_dn~} {~_dk~} get {404} \\= \\) 0 \\( {~_dk~} {~_dn~/keys} \\l? \\// \\) 0 \\( {~_dv~} {~_dn~/~_dk~\`} \\~ \\)}   'set' ><  {name key value \u2192 : store} //
{_dn@ {~_dn~/keys} spill}                                                       'keys' ><  {name \u2192 key\u2026} //

\\)
`,"std/time.s":`{std/time.s  UTC, proleptic Gregorian years 1 through 9999.
 Timestamps are integral Unix seconds. No local time or leap seconds.
 Invalid inputs give time-error. Calendar arithmetic uses 400-year eras
 starting in March so the leap day ends the year.} //
0 \\( _time.s~ 1 \\= \\) <-?
0 \\( 1 _time.s#
std/sys.s.
std/math.s.
std/text.s.

{div floor} '_tquot' ><
{0 \\( 1 _tvalid# \\)} '_tstart' ><
{0 \\( 0 _tvalid# \\)} '_tbad' ><
{_thi@ _tlo@ _tnum@
 {~_tnum~} {~_tnum~} floor same _tbad!
 {~_tnum~} {~_tlo~} {~_thi~} within _tbad!} '_tcheck' ><
{_tvalid~ 1 eq} '_tok' ><
{dup {time-error} differ} 'timeok' ><  {result \u2192 result, ow signals success} //

{_tyear@ {~_tyear~} 4 mod 0 eq 1 0 drop? nip!
 {~_tyear~} 100 mod 0 ne 1 0 drop? nip!
 {~_tyear~} 400 mod 0 eq 1 0 drop? nip! add 1 min mul} '_tleap' ><
{_tstart dup 1 9999 _tcheck _tok {_tleap} {drop {time-error}} if} 'leapyear' ><  {year \u2192 1 or 0} //
{{~_tm~} 2 eq {28 {~_ty~} _tleap add}
 {30 {~_tm~} {~_tm~} 8 _tquot add 2 mod add} if} '_tmonth' ><
{{~_ty~} 1 9999 _tcheck {~_tm~} 1 12 _tcheck} '_tym' ><
{_tm@ _ty@ _tstart _tym _tok {_tmonth} {{time-error}} if} 'monthdays' ><

{_ts@ _tmin@ _th@ _td@ _tm@ _ty@} '_ttake' ><
{{~_ty~} {~_tm~} 3 lt 1 0 drop? nip! sub _ty0@
 {~_tm~} {~_tm~} 3 lt 9 -3 drop? nip! add _tmp@
 {~_ty0~} 365 mul {~_ty0~} 4 _tquot add {~_ty0~} 100 _tquot sub {~_ty0~} 400 _tquot add
 {~_tmp~} 153 mul 2 add 5 _tquot add {~_td~} add 719469 sub
 86400 mul {~_th~} 3600 mul add {~_tmin~} 60 mul add {~_ts~} add} '_tseconds' ><
{{~_td~} 1 _tmonth _tcheck} '_tdaycheck' ><
{_ttake _tstart _tym _tok _tdaycheck?
 {~_th~} 0 23 _tcheck {~_tmin~} 0 59 _tcheck {~_ts~} 0 59 _tcheck
 _tok {_tseconds} {{time-error}} if} 'unixtime' ><  {year month day hour minute second \u2192 seconds} //
{0 0 0 unixtime} 'unixdate' ><  {year month day \u2192 seconds at midnight} //

{_tstart dup -62135596800 253402300799 _tcheck _tok} '_tstamp' ><
{_tsec@ {~_tsec~} 86400 _tquot 719468 add _tz@
 {~_tz~} 146097 _tquot _tera@ {~_tz~} 146097 mod _tdoe@
 {~_tdoe~} {~_tdoe~} 1460 _tquot sub {~_tdoe~} 36524 _tquot add
 {~_tdoe~} 146096 _tquot sub 365 _tquot _tyoe@
 {~_tdoe~} {~_tyoe~} 365 mul sub {~_tyoe~} 4 _tquot sub {~_tyoe~} 100 _tquot add _tdoy@
 {~_tdoy~} 5 mul 2 add 153 _tquot _tmp@
 {~_tyoe~} {~_tera~} 400 mul add {~_tmp~} 10 ge 1 0 drop? nip! add
 {~_tmp~} {~_tmp~} 10 ge -9 3 drop? nip! add
 {~_tdoy~} {~_tmp~} 153 mul 2 add 5 _tquot sub inc
 {~_tsec~} 3600 _tquot 24 mod {~_tsec~} 60 _tquot 60 mod {~_tsec~} 60 mod} '_tparts' ><
{_tstamp {_tparts} {drop {time-error}} if} 'utcparts' ><  {seconds \u2192 year month day hour minute second} //
{_tstamp {86400 _tquot 3 add 7 mod inc} {drop {time-error}} if} 'weekday' ><  {seconds \u2192 Monday 1 through Sunday 7} //
{dup 10 lt {0} {} drop? nip! swap cat} '_tpad' ><
{dup 100 _tquot _tpad swap 100 mod _tpad cat} '_ty4' ><
{_tparts _ttake {~_ty~} _ty4 {-} cat {~_tm~} _tpad cat {-} cat {~_td~} _tpad cat
 {T} cat {~_th~} _tpad cat {:} cat {~_tmin~} _tpad cat {:} cat {~_ts~} _tpad cat {Z} cat} '_tiso' ><
{_tstamp {_tiso} {drop {time-error}} if} 'isoutc' ><  {seconds \u2192 YYYY-MM-DDTHH:MM:SSZ} //
{unixnow isoutc} 'utcnow' ><
{_tstamp {1000 mul} {drop {time-error}} if} 'tomillis' ><
{_tstart dup -62135596800000 253402300799999 _tcheck _tok {1000 _tquot} {drop {time-error}} if} 'frommillis' ><

{_tstamp {86400 _tquot 86400 mul} {drop {time-error}} if} 'daystart' ><  {seconds \u2192 midnight UTC} //
{_tstamp {_tparts _ttake {~_ty~} _ty4 {-} cat {~_tm~} _tpad cat {-} cat {~_td~} _tpad cat}
 {drop {time-error}} if} 'utcdate' ><  {seconds \u2192 YYYY-MM-DD} //
{_tstamp {dup daystart swap _tparts _ttake {~_ty~} 1 1 unixdate sub 86400 div inc}
 {drop {time-error}} if} 'yearday' ><  {seconds \u2192 1 through 366} //

{Parse only the canonical UTC form. Compare the complete rendering to
 reject alternate separators, implicit numeric conversions and overflow.} //
{0 \\( {~_torig~} {-} { } subst {T} { } subst {:} { } subst {Z} {} subst _tflds \\/l
 _tflds 0 _tyi \\[l] _tflds 1 _tmi \\[l] _tflds 2 _tdi \\[l]
 _tflds 3 _thi0 \\[l] _tflds 4 _tni \\[l] _tflds 5 _tsi \\[l] _tflds \\l- \\)
 {~_tyi~} 0 add {~_tmi~} 0 add {~_tdi~} 0 add
 {~_thi0~} 0 add {~_tni~} 0 add {~_tsi~} 0 add
 unixtime dup isoutc {~_torig~} same {time-error} drop? nip!} '_tparse' ><
{{time-error}} '_terror' ><
{1 \\( _torig@ {~_torig~} len 20 eq _terror! _tparse? \\)} 'isoparse' ><  {YYYY-MM-DDTHH:MM:SSZ \u2192 seconds} //
\\)
`,"std/vec.s":`{std/vec.s  planar geometry. Each vector occupies two adjacent values x y.} //
0 \\( _vec.s~ 1 \\= \\) <-?
0 \\(  1 _vec.s#
std/math.s.

{_vy@ _vx@ {~_vx~} {~_vy~} {~_vx~} {~_vy~}}                  'vdup' ><     {a \u2192 a a} //
{_vb@ _va@ _vy@ _vx@ {~_vx~} {~_va~} add {~_vy~} {~_vb~} add} 'vadd' ><     {a b \u2192 a+b} //
{_vb@ _va@ _vy@ _vx@ {~_vx~} {~_va~} sub {~_vy~} {~_vb~} sub} 'vsub' ><     {a b \u2192 a-b} //
{_vk@ _vy@ {~_vk~} mul {~_vy~} {~_vk~} mul}                   'vscale' ><   {a k \u2192 k a} //
{neg swap}                                                     'vperp' ><    {x y \u2192 -y x} //
{_vb@ _va@ _vy@ {~_va~} mul {~_vy~} {~_vb~} mul add}           'vdot' ><     {a b \u2192 dot product} //
{_vb@ _va@ _vy@ {~_vb~} mul {~_vy~} {~_va~} mul sub}           'vcross' ><   {a b \u2192 signed area} //
{sq swap sq add}                                               'vlen2' ><    {a \u2192 squared length} //
{vlen2 sqrt}                                                   'vlen' ><     {a \u2192 length} //
{vsub vlen}                                                    'vdist' ><    {a b \u2192 distance} //
{vdup vlen dup 0 eq inc? 1 swap div vscale}                    'vunit' ><    {a \u2192 unit direction or zero} //
{_vt@ _vqy@ _vqx@ vdup _vpy@ _vpx@ {~_vqx~} {~_vqy~} {~_vpx~} {~_vpy~} vsub {~_vt~} vscale vadd} 'vlerp' ><  {a b t \u2192 point at fraction t} //

{Projection onto a direction of any length. A zero direction contributes zero.} //
{_vny@ _vnx@ {~_vnx~} {~_vny~} vdot {~_vnx~} {~_vny~} vlen2 dup 0 eq inc? div _vp@ {~_vnx~} {~_vny~} {~_vp~} vscale} 'vproject' ><
{_vhy@ _vhx@ vdup {~_vhx~} {~_vhy~} vproject vsub}            'vslide' ><   {velocity normal \u2192 tangential velocity} //
{_vhy@ _vhx@ vdup {~_vhx~} {~_vhy~} vproject 2 vscale vsub}   'vreflect' >< {velocity normal \u2192 reflected velocity} //

{Nearest point on a segment. Coincident endpoints return the endpoint.} //
{_vey@ _vex@ _vsy@ _vsx@
 {~_vsx~} {~_vsy~} vsub
 {~_vex~} {~_vey~} {~_vsx~} {~_vsy~} vsub vdup _vdy@ _vdx@ vdot
 {~_vdx~} {~_vdy~} vlen2 dup 0 eq inc? div 0 1 clamp _vu@
 {~_vdx~} {~_vdy~} {~_vu~} vscale {~_vsx~} {~_vsy~} vadd}     'vclosest' >< {point start end \u2192 closest point} //
\\)
`,"std/vec3.s":`{std/vec3.s  right-handed spatial vectors, three adjacent values x y z} //
0 \\( _vec3.s~ 1 \\= \\) <-?
0 \\( 1 _vec3.s#
std/math.s.

{_wz@ _wy@ _wx@ {~_wx~} {~_wy~} {~_wz~} {~_wx~} {~_wy~} {~_wz~}} 'v3dup' ><   {a \u2192 a a} //
{_wc@ _wb@ _wa@ _wz@ _wy@ {~_wa~} add {~_wy~} {~_wb~} add {~_wz~} {~_wc~} add} 'v3add' ><   {a b \u2192 a+b} //
{_wc@ _wb@ _wa@ _wz@ _wy@ {~_wa~} sub {~_wy~} {~_wb~} sub {~_wz~} {~_wc~} sub} 'v3sub' ><   {a b \u2192 a-b} //
{_wk@ _wz@ _wy@ {~_wk~} mul {~_wy~} {~_wk~} mul {~_wz~} {~_wk~} mul} 'v3scale' ><   {a k \u2192 k a} //
{_wc@ _wb@ _wa@ _wz@ _wy@ {~_wa~} mul {~_wy~} {~_wb~} mul add {~_wz~} {~_wc~} mul add} 'v3dot' ><   {a b \u2192 dot product} //
{_wc@ _wb@ _wa@ _wz@ _wy@ _wx@
 {~_wy~} {~_wc~} mul {~_wz~} {~_wb~} mul sub
 {~_wz~} {~_wa~} mul {~_wx~} {~_wc~} mul sub
 {~_wx~} {~_wb~} mul {~_wy~} {~_wa~} mul sub} 'v3cross' ><   {a b \u2192 a cross b} //
{sq swap sq add swap sq add} 'v3len2' ><   {a \u2192 squared length} //
{v3len2 sqrt} 'v3len' ><   {a \u2192 length} //
{v3sub v3len2} 'v3dist2' ><   {a b \u2192 squared distance} //
{v3dist2 sqrt} 'v3dist' ><   {a b \u2192 distance} //
{v3dup v3len dup 0 eq inc? 1 swap div v3scale} 'v3unit' ><   {a \u2192 unit direction or zero} //
{_wt@ _wqz@ _wqy@ _wqx@ v3dup _wpz@ _wpy@ _wpx@
 {~_wqx~} {~_wqy~} {~_wqz~} {~_wpx~} {~_wpy~} {~_wpz~} v3sub {~_wt~} v3scale v3add} 'v3lerp' ><   {a b t \u2192 point at fraction t} //

{_wnz@ _wny@ _wnx@ {~_wnx~} {~_wny~} {~_wnz~} v3dot
 {~_wnx~} {~_wny~} {~_wnz~} v3len2 dup 0 eq inc? div _wp@
 {~_wnx~} {~_wny~} {~_wnz~} {~_wp~} v3scale} 'v3project' ><   {a direction \u2192 parallel component} //
{_whz@ _why@ _whx@ v3dup {~_whx~} {~_why~} {~_whz~} v3project v3sub} 'v3slide' ><   {velocity normal \u2192 tangential velocity} //
{_whz@ _why@ _whx@ v3dup {~_whx~} {~_why~} {~_whz~} v3project 2 v3scale v3sub} 'v3reflect' ><   {velocity normal \u2192 reflected velocity} //
{_wez@ _wey@ _wex@ _wsz@ _wsy@ _wsx@
 {~_wsx~} {~_wsy~} {~_wsz~} v3sub
 {~_wex~} {~_wey~} {~_wez~} {~_wsx~} {~_wsy~} {~_wsz~} v3sub v3dup _wdz@ _wdy@ _wdx@ v3dot
 {~_wdx~} {~_wdy~} {~_wdz~} v3len2 dup 0 eq inc? div 0 1 clamp _wu@
 {~_wdx~} {~_wdy~} {~_wdz~} {~_wu~} v3scale {~_wsx~} {~_wsy~} {~_wsz~} v3add} 'v3closest' ><   {point start end \u2192 nearest point on segment} //
\\)
`,"std/zip.s":`{Single-disk ZIP with UTF-8 names. Keep the first failure until zipnew.} //
std/entries.s.
std/streams.s.
0 frame _zip.s~ 1 = endframe <-?
0 frame 1 _zip.s#

{30} 'zip.localHeader' ><
{46} 'zip.directoryHeader' ><
{22} 'zip.endRecord' ><
{65535} 'zip.nameLimit' ><
{65534} 'zip.entryLimit' ><   {all ones signals ZIP64} //

{1 zip.compress#} 'zipcompress' ><
{0 zip.compress#} 'zipstore' ><
{0 frame
    {} zip.failure@  0 zip.entries#  0 zip.offset#  0 zip.directorySize#
    zip.names l-  zip.records l-  zip.directory l-  zipstore yes
 endframe} 'zipnew' ><
{0 frame {~zip.entries~} endframe}    'zipcount' ><
{0 frame {~zip.failure~} endframe} 'ziperror' ><
{ziperror {} same}                 'zip.ready' ><

{zip.names n~ :previous [l]
 {~:previous~} {~zip.name~} entrycheck {drop} {zip.failure@} if} zip.compare$

{{~zip.filename~} entryname
 {zip.name@ {~zip.name~} bytelen zip.nameSize#
  {~zip.nameSize~} zip.nameLimit gt
  {{invalid-name} zip.failure@} when
  zip.ready {{~zip.entries~} zip.compare &&&} when}
 {zip.failure@} if} 'zip.validate' ><

{Keep stored bytes when compression fails or expands the payload.} //
{:candidate@ {~:candidate~} bytelen :size#
 {~:candidate~} :size~ :size~ {~zip.size~} lt
 {1 frame zip.packedSize# endframe zip.body@ {0800} zip.method@} {drop drop} if} 'zip.choose' ><

{{0000} zip.method@ {~zip.data~} zip.body@ {~zip.size~} zip.packedSize#
 zip.compress~ 1 eq
 {{~zip.data~} deflatebytes {zip.choose} {drop} if} when} 'zip.pack' ><

{Both records use version 2.0, UTF-8, and midnight on January 1, 1980.} //
{0 frame
    {~zip.data~} crc32 le32 :checksum@
    {~zip.packedSize~}    le32 :packed@
    {~zip.size~}          le32 :original@
    {~zip.nameSize~}      le16 :length@
    {~zip.offset~}        le32 :offset@
    {14000008~zip.method~00002100~:checksum~~:packed~~:original~~:length~0000} :fields@
    {504b0304~:fields~~zip.name~~zip.body~}                      zip.records l
    {504b01021400~:fields~00000000000000000000~:offset~~zip.name~} zip.directory l
    {~zip.name~} zip.names l  zip.entries;
    zip.nextOffset~ zip.offset#  zip.nextSize~ zip.directorySize#
 endframe} 'zip.record' ><

{zip.pack
 {~zip.offset~} zip.localHeader add {~zip.nameSize~} add {~zip.packedSize~} add zip.nextOffset#
 {~zip.directorySize~} zip.directoryHeader add {~zip.nameSize~} add zip.nextSize#
 zip.nextOffset~ zip.nextSize~ add zip.endRecord add bytecapacity gt
 {{archive-too-large} zip.failure@} {zip.record} if} 'zip.append' ><

{2 frame zip.data@ zip.filename@
    zip.ready
    {{~zip.entries~} zip.entryLimit ge
     {{too-many-files} zip.failure@} {zip.validate} if} when
    zip.ready
    {{~zip.data~} bytelen zip.size@ {zip.append} {{invalid-hex} zip.failure@} if} when
    {} zip.body@ {} zip.data@ zip.ready
 endframe} 'zipadd' ><
{asbytes zipadd} 'ziptext' ><

{0 frame
    zip.records   :files   {} l/
    zip.directory :index   {} l/
    {~zip.entries~}       le16 :count@
    {~zip.offset~}        le32 :start@
    {~zip.directorySize~} le32 :length@
    {~:files~~:index~504b050600000000~:count~~:count~~:length~~:start~0000} yes
 endframe} 'zip.finish' ><
{0 frame zip.ready {zip.finish} {{} no} if endframe} 'zipbytes' ><

{2 frame zip.ready
    {0 0 readbytes {zipadd} {zip.failure@ drop} if} {drop drop} if
    zip.ready
 endframe} 'zipfile' ><
{1 frame zip.ready
    {{-} zipbytes publishbytes {drop} {zip.failure@} if} {drop} if
    zip.ready
 endframe} 'zipsave' ><

{The index and writer have independent lifetimes. Only metadata is
 retained. Reopen the same unchanged file for each payload window.} //
{{~index.failure~} {} same} 'index.valid' ><
{2 frame :count@ :start@
    {~index.path~} {~:start~} {~:count~} readbytes
 endframe} 'index.read' ><
{2 frame :count@ :start@
    {~index.record~} {~:start~} {~:count~} bytepart
 endframe} 'index.field' ><
{2 index.field levalue} 'index.short' ><
{4 index.field levalue} 'index.long' ><
{index.read {index.record@} {index.failure@} if} 'index.load' ><

{The final record contains the disk numbers, two counts, directory
 extent and comment length. Reject a signature inside a filename.} //
{4 index.long 0 ne {{multi-disk} index.failure@} when
 10 index.short index.entries#
 8 index.short {~index.entries~} ne {{entry-count} index.failure@} when
 {~index.entries~} zip.entryLimit gt {{zip64} index.failure@} when
 16 index.long index.directory#
 12 index.long bytecapacity gt {{directory-too-large} index.failure@} when
 12 index.long {~index.directory~} add index.end#
 {~index.end~} {~index.marker~} ne {{directory-offset} index.failure@} when
 {~index.end~} zip.endRecord add 20 index.short add {~index.length~} ne
 {{directory-size} index.failure@} when} 'index.footer' ><

{{~index.length~} zip.endRecord sub index.final#
 {~index.final~} zip.endRecord index.load
 index.valid
 {0 4 index.field 504b0506 same
  {{~index.final~} index.marker# index.footer}
  {{~index.length~} zip.nameLimit zip.endRecord add min index.tail#
   {~index.length~} {~index.tail~} sub index.base#
   {~index.base~} {~index.tail~} index.read
   {reversebytes {06054b50} findbytes index.back#
    {~index.back~} zip.endRecord 4 sub lt
    {{missing-directory} index.failure@}
    {{~index.length~} {~index.back~} sub 4 sub index.marker# {~index.marker~} zip.endRecord index.load
     index.valid {index.footer} when} if}
   {index.failure@} if} if} when} 'index.locate' ><

{Writers on a pipe may defer the CRC and lengths until after the
 compressed data. Try all twelve bytes first. The CRC itself may be
 identical to the optional four-byte marker.} //
{12} 'index.descriptorSize' ><
{4}  'index.markerSize' ><

{{~index.stop~} index.descriptorSize add index.after#
 {~index.after~} {~index.directory~} gt
 {{short-descriptor} index.failure@}
 {{~index.stop~} index.descriptorSize index.load} if
 index.valid
 {{~index.record~} {~index.lengths~} differ
  {0 index.markerSize index.field {504b0708} differ
   {{descriptor-mismatch} index.failure@}
   {{~index.after~} index.markerSize add index.after#
    {~index.after~} {~index.directory~} gt
    {{short-descriptor} index.failure@}
    {{~index.stop~} index.markerSize add index.descriptorSize index.read
     {{~index.lengths~} differ {{descriptor-mismatch} index.failure@} when}
     {index.failure@} if} if} if} when} when
 {~index.after~} index.stop#} 'index.descriptor' ><

{The local record has either the final fields or placeholders.} //
{14 12 index.field {~index.lengths~} differ
 {{~index.deferred~} 0 eq
  {{local-sizes} index.failure@}
  {14 12 index.field {} index.descriptorSize padbytes differ
   {{local-sizes} index.failure@} when} if} when} 'index.localSizes' ><

{Local header fields start two bytes earlier than their central copies.
 Compare flags, method, CRC, both sizes and the exact UTF-8 name.} //
{{~index.local~} zip.localHeader index.load
 index.valid
 {0 4 index.field 504b0304 differ {{local-signature} index.failure@} when
  6 4 index.field {~index.options~} differ {{local-options} index.failure@} when
  index.localSizes
  26 index.short {~index.width~} ne {{local-name} index.failure@} when
  {~index.local~} zip.localHeader add index.nameStart#
  {~index.nameStart~} {~index.width~} add 28 index.short add index.payload#
  {~index.payload~} {~index.packed~} add index.stop#
  {~index.stop~} {~index.directory~} gt {{outside-archive} index.failure@} when} when
 index.valid
 {{~index.nameStart~} {~index.width~} index.read
  {{~index.name~} differ {{local-name} index.failure@} when}
  {index.failure@} if} when
 index.valid {{~index.deferred~} 1 eq {index.descriptor} when} when} 'index.agree' ><

{index.valid not <-?
 index.names n~ :prior [l]
 {~:prior~} {~index.name~} entrycheck {drop} {index.failure@} if} index.compare$

{{~index.position~} zip.directoryHeader add {~index.width~} index.read
 {index.name@ 0 index.folder# {~index.name~} entry.directory {1 index.folder#} when
  {~index.folder~} 1 eq {{~index.size~} 0 ne {{invalid member size} index.failure@} when} when
  {~index.name~} {~index.folder~} entry.validate {drop} {index.failure@} if}
 {index.failure@} if
 {Charge both names of each pair before comparing them.} //
 {~index.work~} {~index.nameBytes~} add {~index.width~} {~index.used~} mul add index.work#
 {~index.nameBytes~} {~index.width~} add index.nameBytes#
 {~index.work~} bytecapacity gt {{name-work-limit} index.failure@} when
 index.valid {{~index.used~} index.compare &&&} when} 'index.checkName' ><

{0 4 index.field 504b0102 differ {{directory-signature} index.failure@} when
 34 index.short 0 ne {{multi-disk} index.failure@} when
 8 4 index.field index.options@
 5 1 index.field levalue 3 eq
 {41 1 index.field levalue index.mode#
  {Unix file types are the upper four bits. Accept an unspecified
   type, a directory or a regular file.} //
  {~index.mode~} 16 mod index.permissions#
  {~index.mode~} {~index.permissions~} sub index.type#
  {~index.type~} 0 ne {{~index.type~} 64 ne {{~index.type~} 128 ne
    {{unsupported-type} index.failure@} when} when} when} when
 {Allow the UTF-8 flag and the data descriptor flag independently.} //
 8 index.short 2048 mod index.flags#
 8 index.short 4096 ge {{unsupported-flags} index.failure@} when
 {~index.flags~} 8 mod 0 ne {{unsupported-flags} index.failure@} when
 {~index.flags~} 8 gt {{unsupported-flags} index.failure@} when
 {~index.flags~} 8 div index.deferred#
 10 index.short index.method#
 {~index.method~} 0 ne {{~index.method~} 8 ne {{unsupported-method} index.failure@} when} when
 16 12 index.field index.lengths@
 16 4 index.field index.crc@
 20 index.long index.packed# 24 index.long index.size#
 {~index.method~} 0 eq {{~index.packed~} {~index.size~} ne {{stored-size} index.failure@} when} when
 28 index.short index.width#
 {~index.width~} 0 eq {{invalid-name} index.failure@} when
 {~index.position~} zip.directoryHeader add {~index.width~} add
 30 index.short add 32 index.short add index.next#
 {~index.next~} {~index.end~} gt {{directory-size} index.failure@} when
 42 index.long index.local#
 {~index.local~} zip.localHeader add {~index.directory~} gt {{outside-archive} index.failure@} when
 {~index.local~} {~index.stop~} lt {{overlapping-records} index.failure@} when} 'index.central' ><

{index.valid not <-?
 {~index.position~} zip.directoryHeader index.load
 index.valid {index.central} when
 index.valid {index.checkName} when
 index.valid {index.agree} when
 index.valid
 {{~index.name~} index.names l  {~index.payload~} index.offsets l
  {~index.size~} index.sizes l     {~index.packed~} index.lengthList l
  {~index.method~} index.methods l {~index.crc~} index.checks l
  {~index.next~} index.position# index.used;} when} index.entry$

{0 frame
    index.valid
    {{~index.cursor~} {~index.used~} lt
     {index.names {~index.cursor~} index.selected [l]
      index.offsets {~index.cursor~} index.start [l]
      index.sizes {~index.cursor~} index.bytes [l]
      index.lengthList {~index.cursor~} index.stored [l]
      index.methods {~index.cursor~} index.encoding [l]
      index.checks {~index.cursor~} index.expected [l]
      {~index.selected~} astext}
     {{} index.selected@ 0 index.bytes@ {} yes} if}
    {{~index.failure~} no} if
 endframe} 'index.select' ><

{1 frame index.path@
    {} index.failure@ {} index.selected@ 0 index.bytes@
    index.names l- index.offsets l- index.sizes l-
    index.lengthList l- index.methods l- index.checks l-
    {~index.path~} byteextent {index.length#} {index.failure@} if
    index.valid {{~index.length~} 4294967295 eq {{zip64} index.failure@} when} when
    index.valid {{~index.length~} zip.endRecord lt
      {{missing-directory} index.failure@} {index.locate} if} when
    0 index.work# 0 index.nameBytes# 0 index.stop# 0 index.used# 0 index.cursor#
    index.valid {{~index.directory~} index.position# {~index.entries~} index.entry &&&} when
    index.valid {{~index.position~} {~index.end~} ne {{directory-size} index.failure@} when} when
    index.select
 endframe} 'zipopen' ><
{0 frame {~index.cursor~} {~index.used~} lt {index.cursor;} when index.select endframe} 'zipnext' ><
{0 frame {~index.bytes~} endframe} 'zipsize' ><

{index.names n~ :item [l]
 {~:item~} {~index.wanted~} same {n~ index.cursor#} when} index.match$
{1 frame asbytes index.wanted@
    {~index.used~} index.cursor#
    index.valid {{~index.used~} index.match &&&} when
    index.select {dup {} same {drop {missing-member} no} {yes} if} when
 endframe} 'zipseek' ><

{1 frame inflate.budget@
    {~index.path~} {~index.start~} {~index.stored~} {~inflate.budget~} inflate.open
    {zip} inflate.mode@
    {~index.selected~} {} same {{no-current-member} inflate.stop} when
    {~index.bytes~} inflate.left~ gt {{expansion-limit} inflate.stop} when
    {~index.bytes~} inflate.left# {~index.bytes~} inflate.expectedSize#
    {~index.expected~} inflate.expectedCRC@
    {~index.encoding~} 0 eq
      {1 inflate.active# 1 inflate.final# 0 inflate.kind# {~index.stored~} inflate.remaining#} when
    inflate.status
 endframe} 'zipstream' ><

{zipstream {drop inflateall} when} 'zipreadlimit' ><
{archivebudget zipreadlimit}       'zipread' ><

{2 frame index.take@ index.from@
    {~index.selected~} {} same {{no-current-member} no}
    {{~index.encoding~} 0 ne {{compressed-member} no}
     {{~index.from~} le32 drop {{~index.take~} le32 drop} when
      {{~index.from~} {~index.take~} add {~index.bytes~} le
       {{~index.take~} 0 eq {{} yes}
        {{~index.start~} {~index.from~} add {~index.take~} index.read} if}
       {{outside-member} no} if}
      {{invalid-range} no} if} if} if
 endframe} 'zippart' ><
{call-zipopen} index.failure@ {} index.selected@ 0 index.bytes@ 0 index.used# 0 index.cursor#
zipnew
endframe
`};window.S={Rt:D,LIB:me,CMD_WORDS:ce};})();
