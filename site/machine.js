(()=>{var T={"\u27EA":"fork","\xA6":"lane","\u27EB":"merge","\u2A1D":"join"},C={"[[":"fork","||":"lane","]]":"merge","||>":"join"},H={fork:"\u27EA",lane:"\xA6",merge:"\u27EB",join:"\u2A1D"},v=class extends Error{constructor(t,e){super(t),this.at=e}};function X(s){let t=0,e=s.length,n=[];for(;t<e;){let _=s[t];if(!_.m){n.push(_),t++;continue}if(_.m!=="fork")throw new v(`${H[_.m]} outside a fork`,_.at);n.push(i())}return n;function i(){let _=s[t],d=_.line,o=[],a=!1;for(;t<e;){let l=s[t];if(l.m==="fork"){let f=r();o.push(f),d=f.endLine;continue}if(l.m==="join"){t++,a=!0;break}if(l.m)throw new v(`${H[l.m]} outside a fork`,l.at);if(l.line!==d)break;o.push(l),t++}return{region:o,joined:a,at:_.at}}function r(){let _=s[t++],d=[[]],o=-1;for(;;){if(t>=e)throw new v("\u27EA without \u27EB",_.at);let a=s[t],l=d[d.length-1];if(a.m==="merge")return t++,{fork:d,label:_.label||"",at:_.at,endLine:a.line};if(a.m==="lane"){t++,d.push([]),o=-1;continue}if(a.m==="fork"){o<0&&(o=l.length),l.push(r());continue}if(a.m==="join"){if(o<0)throw new v("\u2A1D with no open fork",a.at);let f=l.splice(o);l.push({region:f,joined:!0,at:f[0].at}),o=-1,t++;continue}l.push(a),t++}}}function W(s){let t=new Map;for(let r of s){if(!r.fork)continue;let _=r.fork.length,d=t.get(r.label);if(d===void 0||d===1)t.set(r.label,_);else if(_!==1&&_!==d)throw new v(`this \u27EA has ${_} lanes where its set has ${d}`,r.at)}let e=[...t.keys()],n=[[]];for(let r of e){let _=[];for(let d of n)for(let o=0;o<t.get(r);o++)_.push([...d,o]);n=_}let i=[];for(let r of n){let _=[[]];for(let d of s){if(!d.fork){for(let f of _)f.push(d);continue}let o=d.fork.length===1?d.fork[0]:d.fork[r[e.indexOf(d.label)]],a=W(o),l=[];for(let f of _)for(let h of a)l.push(f.concat(h));_=l}i.push(..._)}return i}var ct="?!~$`#;:.@",ut=["=","n","r","rc","rn","$","err","eof","out","threads","_","args","argc","?"],j=0,pt=1,bt=2,mt=3,Q=4,gt=5,tt=6,et=7;var wt=10,yt=11,vt=12,xt=13,nt=1/0;function L(s){if(s===0)return"0";if(Number.isNaN(s))return"NaN";if(s===1/0)return"inf";if(s===-1/0)return"-inf";let t=String(s);if(!t.includes("e"))return t;let e=t.match(/^(-?)(\d)(?:\.(\d+))?e([+-]\d+)$/),n=e[1],i=e[2]+(e[3]||""),r=+e[4];return r>=0?n+(r>=i.length-1?i+"0".repeat(r-(i.length-1)):i.slice(0,r+1)+"."+i.slice(r+1)):n+"0."+"0".repeat(-r-1)+i}function Z(s){if(!/^[+-]?((\d+\.?\d*|\.\d+)([eE][+-]?\d+)?|inf|infinity|nan)$/i.test(s))return null;let t=s.toLowerCase().replace(/^\+/,"");return t==="inf"||t==="infinity"?1/0:t==="-inf"||t==="-infinity"?-1/0:t==="nan"||t==="-nan"?NaN:Number(s)}function kt(s){let t=Z(s.trim());return t===null?0:t}function G(s){let t=Z(s);return t===null?null:L(t)===s?t:null}var p=s=>{let t=G(s);return t===null?s:t},c=s=>typeof s=="number"?L(s):typeof s=="string"?s:s.w,w=s=>typeof s=="number"?s:kt(c(s));function N(s,t){return typeof s=="number"&&typeof t=="number"&&!Number.isNaN(s)&&!Number.isNaN(t)?s===t:c(s)===c(t)}var F=s=>s===" "||s===`
`||s==="	"||s==="\r",qt=s=>/[ \n\t\r]/.test(s);function St(s){let t=Array.from(s);return t.length>1&&(t[0]==="\\"||ct.includes(t[t.length-1]))}var rt=new Set(["check","guard","match","proxy"]),at=["check","guard","match","proxy",">",">_","<","<_","w","+w","mv","r","r@","?)","&&&","***","n","+","-","*","/","^","%","!!","=","!=",";","&","==","<<",">>","<<=",">>=","l","-l","[l]","l=","l-","#l","/l","l/","#s","f","+f","@f","f-","f_","_f","?eof","t","-t","<t",">t","sys_unix","sys_unix_ms","sys_mono_ms","sys_pid","#prng","`prng","><","//","<-","<--","(",")","~","##","tcp","#px","px*","px","px[]","@px","px=",">px","px>","@@","@=","json_quote","json_get","json_text","json_type","json_keys","json_set","byte_len","byte_uint","byte_crc","byte_cmp","byte_common","byte_find","byte_le","byte_pad","byte_slice","byte_read","byte_publish","to_hex","from_hex","tcp_listen","tcp_connect","tcp_accept","tcp_send","tcp_recv","tcp_close","udp_bind","udp_send","udp_recv","udp_close","db_open","db_get","db_put","db_del","db_keys","db_begin","db_commit","db_rollback","db_close"],jt=new Set(at),J=s=>jt.has(s)?s:null,ot=at,Y=class{constructor(){this.map=new Map,this.names=[],this.local=[];for(let t of ut)this.sym(t)}sym(t){let e=this.map.get(t);return e!==void 0||(e=this.names.length,this.names.push(t),this.local.push(t.length>1&&t[0]===":"),this.map.set(t,e)),e}name(t){return this.names[t]}};function z(s,t){let e=J(s);if(e)return[rt.has(e)?"native":"cmd",e];let n=Array.from(s);if(n.length>1&&n[0]==="\\"){let _=n.slice(1).join(""),d=J(_);if(d)return["native",d];let o=z(_,t);return o[0]==="word"?["push",p(o[1])]:o}let i=n[n.length-1],r=n.slice(0,-1).join("");if(r)switch(i){case"?":return["cond",!0,z(r,t)];case"!":return["cond",!1,z(r,t)];case"~":return["lookup",t.sym(r)];case"@":return["pop",t.sym(r)];case"$":return["def",t.sym(r)];case"`":return["setmem",t.sym(r)];case"#":return["setnum",t.sym(r)];case";":return["inc",t.sym(r)];case":":return["dec",t.sym(r)];case".":{let _=Array.from(r);return _.length>1&&_[_.length-1]==="."?["callpass",t.sym(_.slice(0,-1).join(""))]:["call",t.sym(r)]}}return["word",s,t.sym(s),G(s)]}function dt(s,t,e){if(!t)return["word",s,e.sym(s),null];if(t==="..")return["callpass",e.sym(s)];let n=Array.from(t),i=n[n.length-1],r=n.slice(0,-1).join("");if(i==="?"||i==="!")return["cond",i==="?",dt(s,r,e)];if(r)throw new Error(`\u27E8${s}\u27E9${t}: unknown suffix`);let _={"~":"lookup","@":"pop",$:"def","`":"setmem","#":"setnum",";":"inc",":":"dec",".":"call"}[i];if(!_)throw new Error(`\u27E8${s}\u27E9${t}: unknown suffix`);return[_,e.sym(s)]}function $t(s,t,e){let n=s.length,i=1,r=t+1,_="",d=[];for(;r<n;){let o=s[r];if(o==="{")i++,_+=o,r++;else if(o==="}"){if(i--,i===0)return _&&d.push(["T",_]),[d,r+1];_+=o,r++}else if(o==="~"&&i===1){let a=r+1;for(;a<n&&s[a]!=="~"&&s[a]!=="{"&&s[a]!=="}"&&!F(s[a]);)a++;a<n&&s[a]==="~"?(a===r+1?_+="~":(_&&(d.push(["T",_]),_=""),d.push(["V",e.sym(s.slice(r+1,a).join(""))])),r=a+1):(_+="~",r++)}else _+=o,r++}throw new Error("unclosed {")}function zt(s,t){let e=[];for(let n of[["T",s],...t]){if(n[0]==="T"&&!n[1])continue;let i=e[e.length-1];n[0]==="T"&&i&&i[0]==="T"?i[1]+=n[1]:e.push([...n])}return e.every(n=>n[0]==="T")?["push",p(e.length?e[e.length-1][1]:"")]:["interp",e]}function st(s,t){let e=Array.from(s),n=e.length,i=[],r=[],_=0;for(;_<n;){if(F(e[_])){_++;continue}let d=_;if(e[_]==="\u27E8"){let f=_+1;for(;f<n&&e[f]!=="\u27E9";)f++;if(f>=n)throw new Error("unclosed \u27E8");let h=e.slice(_+1,f).join(""),u=f+1;for(;u<n&&!F(e[u]);)u++;i.push(dt(h,e.slice(f+1,u).join(""),t)),r.push(d),_=u;continue}let o="",a=!1,l=d;for(;_<n&&!F(e[_]);){let f=e[_];if(T[f]){o&&(i.push(z(o,t)),r.push(l),o="");let h="";if(T[f]==="fork"){let u=/^([A-Za-z_][\w-]*):(?=[^\s⟪¦⟫⨝])/.exec(e.slice(_+1,_+40).join(""));u&&(h=u[1],_+=Array.from(u[0]).length)}i.push(["mark",T[f],h]),r.push(_),_++,l=_;continue}if(f==="{"){let[h,u]=$t(e,_,t);i.push(zt(o,h)),o="",r.push(l),_=u,a=!0;break}else if(f==="'"){let h=_+1;for(;h<n&&e[h]!=="'";)h++;if(h>=n)throw new Error("unclosed '");i.push(["push",p(o+e.slice(_+1,h).join(""))]),o="",r.push(l),_=h+1,a=!0;break}else o+=f,_++}if(!a&&o){let f=C[o]?[C[o],""]:/^\[\[([A-Za-z_][\w-]*):$/.test(o)?["fork",o.slice(2,-1)]:null;i.push(f?["mark",f[0],f[1]]:z(o,t)),r.push(l)}}return Nt({ops:i,spans:r,src:s,unit:-1},e,t)}function Nt(s,t,e){if(!s.ops.some(l=>l[0]==="mark"))return s;let n=[],i=0;for(let l=0;l<=t.length;l++)n.push(i),t[l]===`
`&&i++;let r=s.ops.map((l,f)=>l[0]==="mark"?{m:l[1],label:l[2],at:s.spans[f],line:n[s.spans[f]]}:{v:l,at:s.spans[f],line:n[s.spans[f]]}),_;try{_=X(r)}catch(l){throw l instanceof v?new Error(`at ${l.at}: ${l.message}`):l}let d=l=>{let f=[],h=[];for(let u of l)u.region?(f.push(o(u)),h.push(u.at)):(f.push(u.v),h.push(u.at));return{ops:f,spans:h,src:s.src,unit:s.unit}},o=l=>{let f=l.region.filter(m=>m.fork);if(f.length===1&&f[0].fork.length===1&&f[0].fork[0].length===1&&f[0].fork[0][0].v){let m=f[0].fork[0][0].v,M=m[0]==="word"&&m[1].endsWith("\u2026")&&m[1].length>1?m[1].slice(0,-1):m[0]==="callpass"&&e.name(m[1]).endsWith(".")?e.name(m[1]).slice(0,-1):null;if(M)return["lanes",{spread:e.sym(M),shared:d(l.region.filter(A=>!A.fork)),lanes:[],at:l.at}]}let h;try{h=W(l.region)}catch(m){throw m instanceof v?new Error(`at ${m.at}: ${m.message}`):m}let u=f.every(m=>m.fork.every(M=>M.every(A=>A.v&&A.v[0]==="push")));return["lanes",{lanes:h.map(d),simd:u,at:l.at}]},a=d(_);return a.unit=s.unit,a}var S=(1n<<64n)-1n,V=(s,t)=>(s<<BigInt(t)|s>>BigInt(64-t))&S;function R(s){s.z=s.z+0x9E3779B97F4A7C15n&S;let t=s.z;return t=(t^t>>30n)*0xBF58476D1CE4E5B9n&S,t=(t^t>>27n)*0x94D049BB133111EBn&S,t^t>>31n}var I=class{constructor(t,e){let n={z:(t^V(e,32))&S};this.s=[R(n),R(n),R(n),R(n)]}next(){let t=this.s,e=V(t[1]*5n&S,7)*9n&S,n=t[1]<<17n&S;return t[2]^=t[0],t[3]^=t[1],t[1]^=t[2],t[0]^=t[3],t[2]^=n,t[3]=V(t[3],45),e}f64(){return Number(this.next()>>11n)/2**53}},U=s=>BigInt.asUintN(64,BigInt(Math.trunc(s))),P=()=>BigInt(Math.floor(Math.random()*2**32))<<32n|BigInt(Math.floor(Math.random()*2**32)),E=class extends Error{};function x(s){return s>=1?s>=256?255:Math.floor(s)-1:0}function O(s,t){if(!(s>=0))return-1;let e=Math.floor(s);return e<t?e:-1}function Et(s,t,e,n,i,r){let _=O(t,s.w),d=O(e,s.h);if(_>=0&&d>=0){let o=(d*s.w+_)*3;s.px[o]=x(n),s.px[o+1]=x(i),s.px[o+2]=x(r)}}var B=class extends Error{constructor(t){super("exit "+t),this.code=t}};var D=class{constructor(t={}){this.it=new Y,this.args=[],this.ow=!1,this.mem=[],this.nums=[],this.scripts=[],this.lists=[],this.repl=new Map,this.replNum=!1,this.gen=1,this.bound=nt,this.frames=[],this.units=new Map,this.unitIds=new Map,this.rng=null,this.fs=[],this.touched=[],this.lmap=new Map,this.site=[-1,0],this.ops=0,this.lib=t.lib||{},this.vfs=t.vfs||new Map,this.canvas=null,this.pictures=[],this.write=t.write||(e=>{typeof process<"u"&&process.stdout.write(e)}),this.handles=new Map,this.hostWord=null,this.stdin=t.stdin||null,this.shell=t.shell||null,this.natives=new Map,this.reads=null,this.writes=null,this.tracking=!1,this.lastInterp=null,this.laneAt=null,this.laneStack=[],this.lanesJoined=null,this.laneView=null,this.onJoin=null,this.B={n:1/0},Rt(this)}setArgv(t){this.lists[yt]=t.map(p),this.nset(vt,t.length)}native(t,e){this.natives.set(t,e);let n={val:t,code:{n:e},gen:0,nat:t};this.repl.has(t)||this.repl.set(t,[]),this.repl.get(t).unshift(n)}fail(t){throw new E(this.laneAt!==null?`lane ${this.laneAt}: ${t}`:t)}pop(t){return this.args.length||this.fail(`${t}: stack is empty`),this.args.pop()}name(t){let e=this.it.name(t),n=e.indexOf("");return n<0?e:e.slice(0,n)}l(t){return this.it.local[t]?this.localSym(t):t}localSym(t){let e=Math.max(0,this.fs.length-1),n=t+","+e,i=this.lmap.get(n);return i===void 0&&(i=this.it.sym(this.it.name(t)+""+e),this.it.local[i]=!1,this.lmap.set(n,i)),this.touch(e,i),i}touch(t,e){for(;this.touched.length<=t;)this.touched.push([]);this.touched[t].includes(e)||this.touched[t].push(e)}clearLocals(t){if(t<this.touched.length&&this.touched[t].length){for(let e of this.touched[t])this.mem[e]=void 0,this.nums[e]=void 0,this.lists[e]=void 0,this.scripts[e]=void 0;this.touched[t]=[]}}visible(t){let e=this.repl.get(t);if(!e)return null;for(let n=e.length-1;n>=0;n--)if(e[n].gen<this.bound)return e[n];return null}tryExpand(t){let e=this.visible(t);if(!e)return!1;if(!e.code)this.args.push(e.val);else if(e.code.n){let n=this.bound;this.bound=e.gen,e.code.n(this),this.bound=n}else this.fs.push({body:{ops:e.code.u},pc:0,bound:e.gen,lib:e.lib});return!0}wordRc(t,e,n){if(n!==null){if(this.replNum&&this.tryExpand(t))return;this.args.push(n);return}this.preWord&&this.preWord(t)||this.repl.size&&this.tryExpand(t)||this.hostWord&&this.hostWord(this,t)||this.args.push({w:t,k:e})}cmdSite(t){return!rt.has(t)&&this.repl.size&&this.tryExpand(t)?!1:this.cmd(t)}popTo(t){t=this.l(t),this.args.length||this.fail(`${this.name(t)}@: stack is empty`),this.mset(t,this.args.pop())}cv(){return this.canvas||(this.canvas={w:256,h:256,px:new Uint8Array(256*256*3)}),this.canvas}need(t,e){this.args.length<t&&this.fail(`${e}: needs ${t} args, stack has ${this.args.length}`)}t(t){return c(this.args[t])}optT(t){return t<this.args.length?c(this.args[t]):null}x(t){return w(this.args[t])}argSym(t){let e=this.args[t],n=typeof e=="object"?e.k:this.it.sym(c(e));return this.l(n)}dest(t,e){return this.args.length>t?this.argSym(t):e}nset(t,e){this.nums[t]=e,this.writes&&this.writes.add(t)}mset(t,e){this.mem[t]=e,this.writes&&this.writes.add(t)}wrote(t){this.writes&&this.writes.add(t)}read(t){this.reads&&this.reads.add(t)}getVal(t){return this.reads&&this.reads.add(t),this.mem[t]!==void 0?this.mem[t]:this.nums[t]!==void 0?this.nums[t]:t===xt?String(P()):"404"}interp(t){return c(this.getVal(this.l(t)))}lookup(t){return t=this.l(t),!this.replNum&&this.mem[t]===void 0&&this.nums[t]!==void 0?(this.read(t),this.args.push(this.nums[t]),!1):this.dispatch(this.getVal(t))}dispatch(t){let e=null;if(typeof t=="number"){if(this.replNum&&this.tryExpand(L(t)))return!1}else if(typeof t=="object"){if(this.repl.size&&this.tryExpand(t.w)||this.hostWord&&this.hostWord(this,t.w,!0))return!1}else e=t;if(e!==null&&e&&!qt(e)){let n=J(e);if(n)return this.cmdSite(n);if(St(e)||e[0]==="\u27E8"){let i;if(e[0]==="\u27E8"){let _;try{_=st(e,this.it)}catch{_=null}if(!_||_.ops.length!==1)return this.args.push(t),!1;i=_.ops[0]}else i=z(e,this.it);return this.step(i,!1)==="done"}if(this.repl.size&&this.tryExpand(e)||this.hostWord&&this.hostWord(this,e,!0))return!1}return this.args.push(t),!1}joined(){return this.args.map(c).join(" ")}setMem(t){t=this.l(t);let e=this.args.length===1?this.args.pop():p(this.joined());this.args=[],this.mset(t,e)}setNum(t){t=this.l(t);let e=this.args.length?w(this.args[0]):0;this.args=[],this.nset(t,e)}incBy(t,e){t=this.l(t);let n=1;this.args.length&&(n=w(this.args[0]),this.args=[]);let i=this.nums[t]??0;this.nset(t,i+e*n)}codeOf(t){let e=this.units.get(t);return e||(e=this.reader?this.reader(t):st(t,this.it),e.unit=this.unitIds.has(t)?this.unitIds.get(t):-1,this.units.size>4096&&this.units.clear(),this.units.set(t,e),e)}defScript(t){t=this.l(t);let e=this.joined().replace(/\|/g,"~");this.args=[];let n;try{n=this.codeOf(e)}catch(i){this.fail(`${this.name(t)}$: ${i.message}`)}this.scripts[t]={u:n,b:this.gen}}libTexts(){return this._libTexts||(this._libTexts=new Set(Object.values(this.lib)))}inLib(){let t=this.fs[this.fs.length-1];return!!(t&&t.lib)}libSrc(t){let e=t.replace(/^\.\//,"");return this.lib[e]??null}fileText(t){let e=t.replace(/^\.\//,"");return this.vfs.has(e)?this.vfs.get(e):this.libSrc(e)}frameFor(t){let e=this.scripts[t];if(e)return e.n?(e.n(this),null):{body:{ops:e.u},pc:0,bound:e.b};let n=this.name(t);if(this.fileFrame&&this.fileText(n)!==null)return this.fileFrame(n);this.fail(`${n}.: no script or file named '${n}'`)}call(t){let e=this.frameFor(t);e&&this.fs.push(e)}count(t,e){let n=this.args[t],i=typeof n=="number"?n:Z(c(n).trim())??NaN;if(Number.isFinite(i)&&i>=0&&Number.isInteger(i))return i;this.fail(`${e}: repeat count must be a whole number >= 0, got '${c(n)}'`)}repeat(t){let e=this.count(0,this.name(t)+".");this.fs.push({body:{rep:{k:t,i:0,n:e,amp:!1}},pc:0,bound:this.bound})}callSite(t){t=this.l(t),this.args.length===1?this.repeat(t):this.call(t)}srcFrame(t){let e;try{e=this.codeOf(t)}catch(n){this.fail("parse: "+n.message)}return{body:{ops:e},pc:0,bound:nt}}runSrc(t){this.fs.push(this.srcFrame(t))}fileFrame(t){let e=this.fileText(t);e===null&&this.fail(`${t}: No such file or directory (os error 2)`);let n=this.srcFrame(e);return this.libTexts().has(e)&&(n.lib=!0),n}hostFrame(t){return{body:{host:t},pc:0,bound:this.bound}}guarded(t){try{return t(this),null}catch(e){return this.statusOf(e)}}statusOf(t){let e;if(t instanceof E)e={error:t.message};else if(t instanceof B)e={exit:t.code};else if(t instanceof RangeError)e={error:"too deep: "+t.message};else throw t;for(this.resetFrames(),this.laneView&&this.endView();this.laneStack.length;)this.useState(this.laneStack.pop().fork);return this.laneAt=null,e}resetFrames(){for(;this.fs.length;)this.fs.pop(),this.clearLocals(this.fs.length)}runText(t,e=1/0){let n=this.guarded(i=>i.runSrc(t));return n||this.run(e)}run(t=1/0){t>Number.MAX_SAFE_INTEGER&&(t=Number.MAX_SAFE_INTEGER);let e={n:t},n=this.B;this.B=e;try{let i=this.runTo(0);return this.ops+=t-e.n,i}catch(i){return this.ops+=t-e.n,this.statusOf(i)}finally{this.B=n}}runTo(t){for(;;)try{return this.runInner(this.B,t)}catch(e){if(!(e instanceof E)||!this.recover||!this.recover(e,t))throw e}}recover(t,e){let n=this.fs.length-1;for(;n>=e&&!this.fs[n].catch;)n--;if(n<e)return!1;let i=this.fs[n].catch;for(;this.fs.length>n;)this.fs.pop(),this.clearLocals(this.fs.length);for(this.frames.length=Math.min(this.frames.length,i.frames);this.laneStack.length>i.lanes;)this.useState(this.laneStack.pop().fork);return this.laneAt=i.laneAt,this.args=[],this.mset(tt,p(t.message)),this.runSrc(i.h),!0}st(t){this.fs.length>t+1&&this.runTo(t+1),this.bound=this.fs[t].bound}endFrame(t){this.clearLocals(t),this.fs.splice(t,1),t<this.touched.length&&this.touched.splice(t,1)}tailInto(t,e){this.clearLocals(t);let n=this.frameFor(e);if(n)if(this.fs.length>t+1){let i=this.fs.splice(t+1);this.fs[t]=n,this.fs.push(...i)}else this.fs[t]=n;else this.endFrame(t)}canFastTail(t){return this.fs.length===t+1&&!(this.touched[t]&&this.touched[t].length)}runInner(t,e=0){for(;;){let n=this.fs.length;if(n<=e)return"done";if(t.n<=0)return"ran";let i=n-1,r=this.fs[i];this.bound=r.bound;let _=r.body;if(_.ops&&_.ops.fn){t.n--;let d=_.ops.fn(this,i);d&&d.tail!==void 0?this.tailInto(i,d.tail):this.endFrame(i)}else if(_.ops){if(this.interpret(t,i,r))return"ran"}else _.rep?(t.n--,this.repStep(i,_.rep)):_.host&&(t.n--,this.endFrame(i),_.host(this))}}interpret(t,e,n){let i=n.body.ops,r=i.ops.length,_=n.pc;for(;;){let d="end",o=0;for(;_<r;){if(t.n<=0)return this.fs[e].pc=_,!0;t.n--,this.site=[i.unit,_],this.siteCode=i;let a=i.ops[_];_++;let l=this.step(a,_===r);if(l==="done"){this.fs.length=e+1,d="end";break}if(l&&l.tail!==void 0){d="tail",o=l.tail;break}if(this.fs.length!==e+1){d="pushed";break}}if(d==="end")this.endFrame(e);else if(d==="pushed")_===r?this.endFrame(e):this.fs[e].pc=_;else{if(this.canFastTail(e)){let a=this.scripts[o];if(a&&a.u){this.fs[e].body={ops:a.u},this.fs[e].bound=a.b,this.fs[e].pc=0,this.bound=a.b,i=a.u,r=i.ops.length,_=0;continue}}this.tailInto(e,o)}return!1}}repStep(t,e){if(e.i<e.n){let n=e.i;e.i++,e.amp&&this.nset(pt,n),this.args=[],this.call(e.k)}else this.args=[],this.endFrame(t)}step(t,e){switch(t[0]){case"push":this.args.push(t[1]);break;case"interp":this.interpOp(t[1]);break;case"lanes":this.lanesOp(t[1]);break;case"word":this.wordRc(t[1],t[2],t[3]);break;case"cmd":if(this.cmdSite(t[1]))return"done";break;case"native":if(this.cmd(t[1]))return"done";break;case"pop":this.popTo(t[1]);break;case"lookup":if(this.lookup(t[1]))return"done";break;case"def":this.defScript(t[1]);break;case"setmem":this.setMem(t[1]);break;case"setnum":this.setNum(t[1]);break;case"inc":this.incBy(t[1],1);break;case"dec":this.incBy(t[1],-1);break;case"call":{let n=this.l(t[1]);if(e)return this.args.length===1?(this.repeat(n),null):{tail:n};this.args.length===1?this.repeat(n):this.call(n);break}case"callpass":{let n=this.l(t[1]);if(e)return{tail:n};this.call(n);break}case"cond":if(this.ow===t[1])return this.step(t[2],e);break}return null}interpOp(t){let e=this.reads,n=this.tracking?new Set:null;n&&(this.reads=n);let i="";for(let _ of t)i+=_[0]==="T"?_[1]:this.interp(_[1]);this.reads=e;let r=p(i);if(this.args.push(r),n){if(e)for(let _ of n)e.add(_);this.lastInterp={v:r,parts:t,reads:n,at:this.args.length}}}state(){return{mem:this.mem,nums:this.nums,lists:this.lists,scripts:this.scripts,repl:this.repl}}useState(t){this.mem=t.mem,this.nums=t.nums,this.lists=t.lists,this.scripts=t.scripts,this.repl=t.repl}copyState(t){return{mem:t.mem.slice(),nums:t.nums.slice(),lists:t.lists.map(e=>e&&e.slice()),scripts:t.scripts.slice(),repl:new Map([...t.repl].map(([e,n])=>[e,n.slice()]))}}laneWrites(t,e){let n=new Set,i=new Set,r=Math.max(t.mem.length,t.nums.length,t.lists.length,t.scripts.length);for(let _=0;_<r;_++){let d=t.lists[_],o=e.lists[_],a=d!==o&&(!d||!o||d.length!==o.length||d.some((l,f)=>l!==o[f]));(t.mem[_]!==e.mem[_]||t.nums[_]!==e.nums[_]||t.scripts[_]!==e.scripts[_]||a)&&n.add(_)}for(let[_,d]of t.repl){let o=e.repl.get(_);(!o||o.length!==d.length||d.some((a,l)=>a!==o[l]))&&i.add(_)}return{names:n,repl:i}}lanesOp(t){let e=this.args,n={L:t,fork:this.state(),lanes:[],laneAt:this.laneAt,view:this.laneView,ow0:this.ow};this.endView(),this.laneStack.push(n);let i=t.spread!=null?(this.lists[this.l(t.spread)]||[]).slice():null,r=i?i.length:t.lanes.length,_=this.bound,d=-1,o=()=>{if(d>=0){let a=this.state();n.lanes[d]={args:this.args,st:a,w:this.laneWrites(a,n.fork)},this.useState(n.fork)}if(d++,d>=r){this.joinLanes(n,e);return}this.fs.push(this.hostFrame(o)),this.args=i?[...e,i[d]]:e.slice(),this.useState(this.copyState(n.fork)),this.laneAt=d,this.ow=n.ow0,this.fs.push({body:{ops:i?t.shared:t.lanes[d]},pc:0,bound:_})};this.fs.push(this.hostFrame(o)),this.args=[]}joinLanes(t,e){this.useState(t.fork),this.ow=t.ow0,this.laneStack.pop(),this.laneAt=t.laneAt,this.args=e,this.lanesJoined=t,this.onJoin&&this.onJoin(t)}joinedLanes(t){return this.lanesJoined||this.fail(`${t}: no joined lanes`),this.lanesJoined.lanes}viewLane(t){this.endView();let e=this.joinedLanes("lane")[t];e||this.fail(`lane: no lane ${t}, there are ${this.lanesJoined.lanes.length}`);let n=[];for(let r of e.w.names)n.push([r,this.mem[r],this.nums[r],this.lists[r],this.scripts[r]]),this.mem[r]=e.st.mem[r],this.nums[r]=e.st.nums[r],this.lists[r]=e.st.lists[r],this.scripts[r]=e.st.scripts[r];let i=[];for(let r of e.w.repl)i.push([r,this.repl.get(r)]),this.repl.set(r,e.st.repl.get(r));this.laneView={lane:e,saved:n,savedR:i}}endView(){let t=this.laneView;if(!t)return;let e=t.lane.st;for(let[n,i,r,_,d]of t.saved)this.mem[n]===e.mem[n]&&(this.mem[n]=i),this.nums[n]===e.nums[n]&&(this.nums[n]=r),this.lists[n]===e.lists[n]&&(this.lists[n]=_),this.scripts[n]===e.scripts[n]&&(this.scripts[n]=d);for(let[n,i]of t.savedR)this.repl.get(n)===e.repl.get(n)&&(i?this.repl.set(n,i):this.repl.delete(n));this.laneView=null}onErr(t,e){if(this.args.length>t){let n=this.t(t);this.args=[],this.mset(tt,p(e)),this.runSrc(n)}else this.fail(e)}list(t){return this.lists[t]||(this.lists[t]=[]),this.lists[t]}seedOf(){return this.args.length?this.args.length===1?[U(this.x(0)),0n]:[U(this.x(0)),U(this.x(1))]:null}handle(t){let e=this.handles.get(t);if(!e)throw new Error("no open file");return e}cmd(t){let e=Tt[t];e||this.fail(`${t}: not part of this page`);let n=e.call(this,t);return n!==void 0?n:(this.args=[],!1)}};function $(s){this.need(2,s);let t=this.x(0),e=this.x(1),n=s==="+"?t+e:s==="-"?t-e:s==="*"?t*e:s==="/"?t/e:s==="^"?Math.pow(t,e):t%e;s==="%"&&n<0&&(n+=Math.abs(e)),this.nset(this.dest(2,j),n)}function k(s){this.need(2,s);let t=this.args[0],e=this.args[1];this.ow=lt(s,t,e,this.ow)}function lt(s,t,e,n){return s==="="?N(t,e):s==="!="?!N(t,e):s===";"?n&&!N(t,e):s==="&"?n&&N(t,e):s==="=="?w(t)===w(e):s==="<<"?w(t)<w(e):s===">>"?w(t)>w(e):s==="<<="?w(t)<=w(e):w(t)>=w(e)}function g(s){this.fail(`${s}: threads and the network are not part of the browser machine`)}function it(s){let t=s.seedOf();return t?s.rng=new I(t[0],t[1]):s.rng||(s.rng=new I(P(),P())),s.rng}function K(s){if(/[\uD800-\uDFFF]/u.test(s))throw new Error("invalid JSON");return JSON.stringify(s).replace(/\\(?:\\|b|f)/g,t=>t==="\\b"?"\\u0008":t==="\\f"?"\\u000c":t)}function ft(s){return Object.keys(s).sort((t,e)=>{let n=Array.from(t),i=Array.from(e);for(let r=0;r<Math.min(n.length,i.length);r++){let _=n[r].codePointAt(0)-i[r].codePointAt(0);if(_)return _}return n.length-i.length})}function q(s,t=0){if(t>200)throw new Error("invalid JSON");if(s===null||typeof s=="boolean")return String(s);if(typeof s=="string")return K(s);if(typeof s=="number"){if(!Number.isFinite(s))throw new Error("invalid JSON");return L(s)}return Array.isArray(s)?"["+s.map(e=>q(e,t+1)).join(",")+"]":"{"+ft(s).map(e=>K(e)+":"+q(s[e],t+1)).join(",")+"}"}function _t(s){let t;try{t=JSON.parse(s)}catch{throw new Error("invalid JSON")}return q(t),t}function Mt(s,t,e,n){let i=a=>{if(a.length>33554432||a.length%2||/[^0-9a-f]/i.test(a))throw new Error("invalid hex");return a.toLowerCase()},r=a=>{if(!/^\+?[0-9]+$/.test(a)||Number(a)>16777216)throw new Error("invalid byte count");return Number(a)};if(s==="byte_le"){if(!/^\+?[0-9]+$/.test(t)||Number(t)>4294967295)throw new Error("invalid unsigned integer");let a=r(e);if(a<1||a>4||Number(t)>=256**a)throw new Error("integer does not fit");return Number(t).toString(16).padStart(a*2,"0").match(/../g).reverse().join("")}let _=i(t);if(s==="byte_len")return String(_.length/2);if(s==="byte_uint"){if(!_||_.length>8)throw new Error("expected one to four bytes");return String(parseInt(_.match(/../g).reverse().join(""),16))}if(s==="byte_slice"){let a=r(e)*2,l=a+r(n)*2;if(l>_.length)throw new Error("slice out of bounds");return _.slice(a,l)}if(s==="byte_pad"){let a=r(e)*2;if(a<_.length)throw new Error("padding would truncate");return _.padEnd(a,"0")}if(s==="byte_crc"){let a=-1;for(let l=0;l<_.length;l+=2){a^=parseInt(_.slice(l,l+2),16);for(let f=0;f<8;f++)a=a>>>1^(a&1?3988292384:0)}return String(~a>>>0)}let d=i(e);if(s==="byte_find"){let a=_.indexOf(d);for(;a>=0&&a%2;)a=_.indexOf(d,a+1);return String(a<0?-1:a/2)}if(s==="byte_cmp")return String(_===d?0:_<d?-1:1);let o=0;for(;o<_.length&&_[o]===d[o];)o++;return String(Math.floor(o/2))}function At(s,t,e,n){if(s.startsWith("byte_"))return Mt(s,t,e,n);if(s==="to_hex")return Array.from(new TextEncoder().encode(t),a=>a.toString(16).padStart(2,"0")).join("");if(s==="from_hex"){if(t.length%2||/[^0-9a-f]/i.test(t))throw new Error("invalid hex");let a=Uint8Array.from(t.match(/../g)||[],l=>parseInt(l,16));try{return new TextDecoder("utf-8",{fatal:!0,ignoreBOM:!0}).decode(a)}catch{throw new Error("invalid UTF-8")}}if(s==="json_quote")return K(t);let i=_t(t);if(e&&!e.startsWith("/")||/~(?![01])/.test(e))throw new Error("invalid pointer");let r=e.split("/").slice(1).map(a=>a.replace(/~1/g,"/").replace(/~0/g,"~")),_=s==="json_set",d=_&&_t(n);if(_&&!r.length)return q(d);let o=i;for(let a=0;a<r.length;a++){let l=r[a],f=_&&a===r.length-1;if(o===null||typeof o!="object")throw new Error("missing");if(Array.isArray(o)){if(f&&l==="-")return o.push(d),q(i);if(!/^(0|[1-9][0-9]*)$/.test(l))throw new Error("invalid index");if(+l>=o.length)throw new Error("missing")}if(f)return Object.defineProperty(o,l,{value:d,enumerable:!0,writable:!0,configurable:!0}),q(i);if(!Object.prototype.hasOwnProperty.call(o,l))throw new Error("missing");o=o[l]}if(s==="json_type")return o===null?"null":Array.isArray(o)?"array":typeof o;if(s==="json_text"){if(typeof o!="string")throw new Error("expected string");return o}if(s==="json_keys"){if(o===null||typeof o!="object"||Array.isArray(o))throw new Error("expected object");return q(ft(o))}return q(o)}function b(s){let t=["json_set","byte_slice"].includes(s)?3:["json_quote","to_hex","from_hex","byte_crc","byte_len","byte_uint"].includes(s)?1:2;this.need(t+1,s),this.args.length!==t+1&&this.fail(s+": expected "+(t+1)+" args");let e=this.argSym(t),n;try{n=At(s,this.t(0),this.optT(1),this.optT(2)),this.ow=!0}catch(i){n=i.message,this.ow=!1}this.mset(e,p(n))}function y(s){this.fail(s+": disk stores need the native host")}var Tt={json_quote:b,json_get:b,json_text:b,json_type:b,json_keys:b,json_set:b,byte_len:b,byte_uint:b,byte_crc:b,byte_cmp:b,byte_common:b,byte_find:b,byte_le:b,byte_pad:b,byte_slice:b,byte_read:y,byte_publish:y,to_hex:b,from_hex:b,tcp_listen:g,tcp_connect:g,tcp_accept:g,tcp_send:g,tcp_recv:g,tcp_close:g,udp_bind:g,udp_send:g,udp_recv:g,udp_close:g,db_open:y,db_get:y,db_put:y,db_del:y,db_keys:y,db_begin:y,db_commit:y,db_rollback:y,db_close:y,">"(){this.write(`
`+this.args.map(s=>" "+c(s)).join(""))},">_"(){this.write(this.args.map(c).join(""))},"<"(s){this.need(1,s);let t=this.t(0);this.shell||this.fail("<: no shell in the browser");let e;try{e=this.shell(t)}catch(n){this.fail(`<: ${t}: ${n.message}`)}this.mset(bt,p(e.out)),this.nset(mt,e.code)},"<_"(){let s=this.dest(0,wt),t=this.stdin?this.stdin():null;this.mset(s,p(t===null?"":t)),this.mset(et,t===null?1:0)},w(s){this.need(2,s),this.vfs.set(this.t(0),this.t(1))},"+w"(s){this.need(2,s),this.vfs.set(this.t(0),(this.vfs.get(this.t(0))||"")+this.t(1))},mv(s){this.need(2,s);let t=this.t(0),e=this.t(1);this.vfs.has(t)||this.fail(`mv: ${t} ${e}: No such file or directory (os error 2)`),this.vfs.set(e,this.vfs.get(t)),this.vfs.delete(t)},r(s){this.need(1,s);let t=this.t(0),e=this.args.length>1?this.argSym(1):this.argSym(0),n=this.fileText(t);n===null&&this.fail(`r: ${t}: No such file or directory (os error 2)`),this.mset(e,p(n))},"r@"(s){this.need(4,s);let t=this.t(0),e=this.x(1),n=this.x(2),i=this.argSym(3),r=this.fileText(t);r===null&&this.fail(`r@: ${t}: No such file or directory (os error 2)`);let _=new TextEncoder().encode(r).slice(e,e+n);this.mset(i,p(new TextDecoder().decode(_)))},check(s){this.need(3,s);let t=c(this.args.pop());["=","!=","==","<<",">>","<<=",">>="].includes(t)||this.fail("check: expected =, !=, ==, <<, >>, <<= or >>=");let e=this.args.pop(),n=this.args.pop();return this.args.push(Number(lt(t,n,e,!1))),!1},guard(s){this.need(3,s);let t=this.args.pop(),e=this.args.pop();return this.runSrc(c(w(this.args.pop())!==0?e:t)),!1},match(){let s=this.args.length;(s<4||s%2)&&this.fail("match: expected subject, key/body pairs and default");let t=1;for(;t<s-1&&!N(this.args[0],this.args[t]);)t+=2;let e=this.t(t===s-1?t:t+1);return this.args=[],this.runSrc(e),!1},proxy(){(this.args.length!==3||!this.t(2))&&this.fail("proxy: expected getter, setter and nonempty name");let s=["get","set"].map((t,e)=>{let n=this.t(2)+"."+t,i=this.l(this.it.sym(n));try{return[i,this.codeOf(this.t(e).replace(/\|/g,"~"))]}catch(r){this.fail(n+"$: "+r.message)}});for(let[t,e]of s)this.scripts[t]={u:e,b:this.gen}},"?)"(s){this.need(2,s);let t=this.t(0),e=this.t(1),n=this.optT(2);this.args=[];let i=t.split(/\s+/).filter(Boolean),r=null;for(let d=0;d+1<i.length;d+=2)if(i[d]===e){r=i[d+1];break}let _=r??n;return _!==null&&this.runSrc(_),!1},"&&&"(s){this.need(2,s);let t=this.count(0,"&&&"),e=this.argSym(1);this.fs.push({body:{rep:{k:e,i:0,n:t,amp:!0}},pc:0,bound:this.bound})},"***":g,t:g,"-t":g,"<t":g,">t":g,tcp:g,n(s){this.need(2,s);let t=this.x(0);this.nset(this.argSym(1),t)},"#px"(s){this.need(2,s);let t=_=>_>=1?_>65535?65535:Math.floor(_):1,e=t(this.x(0)),n=t(this.x(1)),i=this.cv();e*n>268435456&&this.fail(`#px: ${e} ${n} is more than 268435456 pixels`);let r=new Uint8Array(e*n*3);for(let _=0;_<Math.min(n,i.h);_++)r.set(i.px.subarray(_*i.w*3,_*i.w*3+Math.min(e,i.w)*3),_*e*3);i.w=e,i.h=n,i.px=r},"px*"(s){this.need(3,s);let t=this.cv(),e=[x(this.x(0)),x(this.x(1)),x(this.x(2))];for(let n=0;n<t.w*t.h;n++)t.px.set(e,n*3)},px(s){this.need(5,s),Et(this.cv(),this.x(0),this.x(1),this.x(2),this.x(3),this.x(4))},"px[]"(s){this.need(7,s);let t=this.cv(),e=[0,1,2,3,4,5,6].map(a=>this.x(a)),n=(a,l,f)=>{if(a!==a||l!==l)return[0,0];let h=Math.max(0,Math.floor(a)),u=Math.min(f,Math.floor(a)+Math.floor(l));return u>h?[h,u]:[0,0]},[i,r]=n(e[0],e[2],t.w),[_,d]=n(e[1],e[3],t.h),o=[x(e[4]),x(e[5]),x(e[6])];for(let a=_;a<d;a++)for(let l=i;l<r;l++)t.px.set(o,(a*t.w+l)*3)},"@px"(s){this.need(5,s);let t=this.cv(),e=O(this.x(0),t.w),n=O(this.x(1),t.h),i=e<0||n<0?[1,1,1]:[0,1,2].map(r=>t.px[(n*t.w+e)*3+r]+1);for(let r=0;r<3;r++)this.nset(this.argSym(2+r),i[r])},"px="(s){this.need(3,s);let t=this.cv(),e=t.w*t.h;for(let n=0;n<3;n++){let i=this.argSym(n);this.read(i);let r=this.lists[i]||[];for(let _=0;_<r.length&&_<e;_++)t.px[_*3+n]=x(w(r[_]))}},"@@"(s){this.need(1,s);let t=this.args.length,e=this.t(0),n=t>=3?[Math.max(0,Math.floor(this.x(1))),Math.max(0,Math.floor(this.x(2)))]:null,i=[];for(let r=n?n[0]:0;!n||r<n[0]+n[1];r++){let _=this.l(this.it.sym(e+r));if(!(this.mem[_]!==void 0||this.nums[_]!==void 0)&&!n)break;i.push(this.getVal(_))}return this.args=i,!1},"@="(s){this.need(1,s);let t=this.args.length,e=this.t(t-1);for(let n=0;n<t-1;n++){let i=this.l(this.it.sym(e+n)),r=this.args[n];typeof r=="number"?this.nset(i,r):this.mset(i,r)}},"px>"(){this.cv(),this.ow=!1;for(let[s,t]of[["tick",0],["sec",0],["mx",-1],["my",-1],["mb",0]])this.nset(this.it.sym(s),t);for(let s of["key","keys"])this.mset(this.it.sym(s),"")},">px"(s){this.need(1,s);let t=this.cv(),e=this.t(0);this.pictures.push({path:e,w:t.w,h:t.h,px:t.px.slice()}),this.vfs.set(e,`(a ${t.w} \xD7 ${t.h} picture)`)},"+":$,"-":$,"*":$,"/":$,"^":$,"%":$,"!!"(){this.ow=!this.ow},"=":k,"!=":k,";":k,"&":k,"==":k,"<<":k,">>":k,"<<=":k,">>=":k,l(s){this.need(2,s);let t=this.args.length,e=this.argSym(t-1),n=this.list(e);for(let i=0;i<t-1;i++)n.push(this.args[i]);this.wrote(e)},"-l"(s){this.need(1,s);let t=this.argSym(0),e=this.list(t);this.wrote(t),this.mset(gt,e.length?e.pop():"404")},"[l]"(s){this.need(3,s);let t=this.argSym(0),e=Math.trunc(this.x(1)),n=this.argSym(2);this.read(t);let i=this.list(t);e<0&&(e+=i.length),e>=0&&e<i.length&&this.mset(n,i[e])},"l="(s){this.need(3,s);let t=this.args[0],e=this.argSym(1),n=Math.trunc(this.x(2)),i=this.list(e);this.wrote(e),n<0&&(n+=i.length),n>=0&&n<i.length&&(i[n]=t)},"l-"(s){this.need(1,s);let t=this.argSym(0);this.lists[t]=void 0,this.wrote(t)},"#l"(s){this.need(1,s);let t=this.argSym(0);this.read(t);let e=this.lists[t];this.nset(this.dest(1,j),e?e.length:0)},"/l"(s){this.need(2,s);let t=this.t(0),e=this.argSym(1),n=this.optT(2),i=n===null?t.split(/[ \n\t\r\f\v]+/).filter(Boolean):n===""?Array.from(t):t.split(n);this.lists[e]=i.map(p),this.wrote(e)},"l/"(s){this.need(2,s);let t=this.argSym(0),e=this.argSym(1),n=this.optT(2)??" ";this.read(t);let i=this.lists[t];this.mset(e,p(i?i.map(c).join(n):""))},"#s"(s){this.need(1,s);let t=Array.from(c(this.args[0])).length;this.nset(this.dest(1,j),t)},f(s){this.need(3,s);let t=this.t(0),e=this.t(2),n=this.argSym(1),i=this.vfs.get(t);if(i===void 0){if(e[0]==="r")return this.onErr(3,`f: ${t}: No such file or directory (os error 2)`),!1;i=""}e[0]==="w"&&(i=""),this.vfs.set(t,i),this.handles.set(n,{path:t,pos:e[0]==="a"?i.length:0,eof:!1})},"+f"(s){this.need(3,s);let t=this.argSym(0),e=this.x(1),n=this.argSym(2),i=this.handles.get(t);if(!i)return this.onErr(3,`+f: ${this.name(t)}: no open file`),!1;let r=this.mem[n]!==void 0?c(this.mem[n]):"",_=this.vfs.get(i.path);this.vfs.set(i.path,_.slice(0,e).padEnd(e,"\0")+r+_.slice(e+r.length))},"@f"(s){this.need(4,s);let t=this.argSym(0),e=this.x(1),n=this.x(2),i=this.argSym(3),r=this.handles.get(t);r||this.fail(`@f: ${this.name(t)}: no open file`);let _=this.vfs.get(r.path).slice(e,e+n);r.eof=_.length<n,this.mset(i,p(_))},"f-"(s){this.need(1,s),this.handles.delete(this.argSym(0))},f_(s){this.need(2,s);let t=this.argSym(0),e=this.handles.get(t);if(!e)return this.onErr(2,`f_: ${this.name(t)}: no open file`),!1;let n=this.vfs.get(e.path),i=this.t(1)+`
`;this.vfs.set(e.path,n.slice(0,e.pos)+i+n.slice(e.pos+i.length)),e.pos+=i.length},_f(s){this.need(2,s);let t=this.argSym(0),e=this.argSym(1),n=this.handles.get(t);n||this.fail(`_f: ${this.name(t)}: no open file`);let i=this.vfs.get(n.path);if(n.pos>=i.length){n.eof=!0,this.mset(e,"");return}let r=i.indexOf(`
`,n.pos);r<0&&(r=i.length);let _=i.slice(n.pos,r);n.pos=Math.min(i.length,r+1),_.endsWith("\r")&&(_=_.slice(0,-1)),this.mset(e,p(_))},"?eof"(s){this.need(1,s);let t=this.handles.get(this.argSym(0));this.mset(et,!t||t.eof?1:0)},sys_unix(){this.nset(this.dest(0,j),Math.floor(Date.now()/1e3))},sys_unix_ms(){this.nset(this.dest(0,j),Date.now())},sys_mono_ms(){this.nset(this.dest(0,j),Math.floor(globalThis.performance.now()))},sys_pid(){this.nset(this.dest(0,j),0)},"#prng"(){let s=it(this);this.nset(this.dest(2,Q),s.f64())},"`prng"(){let s="abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ",t=it(this),e=this.dest(2,Q),n="";for(let i=0;i<32;i++)n+=s[Number(t.next()%52n)];this.mset(e,p(n))},"><"(s){this.need(2,s);let t=this.t(1),e=this.args[0],n=null;try{n=this.codeOf(c(e))}catch{}G(t)!==null&&(this.replNum=!0);let i=this.gen++;this.repl.has(t)||this.repl.set(t,[]);let r=!!(this.siteCode&&this.libTexts().has(this.siteCode.src));this.repl.get(t).push({val:e,code:n?{u:n}:null,gen:i,lib:r})},"("(s){this.need(1,s);let t=this.args.length-1,e=this.count(t,"(");this.args.pop();let n=Math.min(e,t);return this.frames.push(this.args.splice(0,t-n)),!1},")"(){let s=this.frames.pop();return s||this.fail("): no open frame"),this.args=s.concat(this.args),!1},"~"(){return this.args.length||this.fail("~: stack is empty"),this.runSrc(c(this.args.pop())),!1},"##"(){return this.args.push(this.args.length),!1},"//"(){},"<-"(){return!0},"<--"(){throw new B(this.args.length?Math.trunc(w(this.args[0])):0)}};function Rt(s){let t=(e,n)=>s.native(e,n);t("lanes",e=>{e.args.push(e.joinedLanes("lanes").length)}),t("lane",e=>{let n=e.count(e.args.length-1,"lane");e.args.pop(),e.viewLane(n),e.args.push(...e.lanesJoined.lanes[n].args)}),t("endlane",e=>e.endView()),t("collect",e=>{for(let n of e.joinedLanes("collect"))e.args.push(...n.args)}),t("into",e=>{e.need(1,"into");let n=e.argSym(e.args.length-1);e.args.pop();let i=[];for(let r of e.joinedLanes("into"))i.push(...r.args);e.lists[n]=i,e.wrote(n)}),t("reduce",e=>{let n=c(e.pop("reduce")),i=e.joinedLanes("reduce");if(i.length){e.args.push(...i[0].args);for(let r=i.length-1;r>=1;r--)e.fs.push(e.srcFrame(n)),e.fs.push(e.hostFrame(()=>e.args.push(...i[r].args)))}}),t("lanewise",e=>{let n=c(e.pop("lanewise")),i=e.lanesJoined,r=e.joinedLanes("lanewise");e.endView();let _=e.args,d=e.state(),o=e.ow;e.fs.push(e.hostFrame(()=>{e.useState(d),e.args=_,e.laneAt=i.laneAt,e.ow=o}));for(let a=r.length-1;a>=0;a--)e.fs.push(e.hostFrame(()=>{let l=e.state();r[a]={args:e.args,st:l,w:e.laneWrites(l,i.fork)}})),e.fs.push(e.srcFrame(n)),e.fs.push(e.hostFrame(()=>{e.useState(r[a].st),e.args=r[a].args.slice(),e.laneAt=a,e.ow=o}));e.args=[]}),t("try",e=>{let n=c(e.pop("try")),i=c(e.pop("try"));e.args=[];let r=e.hostFrame(()=>{});r.catch={h:n,frames:e.frames.length,lanes:e.laneStack.length,laneAt:e.laneAt},e.fs.push(r),e.runSrc(i)})}var ht={"std/all.s":`{std/all.s  the general library in one word: core, line, text, math, time, money, vec, vec3, curve, check} //
std/core.s.
std/line.s.
std/text.s.
std/math.s.
std/time.s.
std/money.s.
std/vec.s.
std/vec3.s.
std/curve.s.
std/check.s.
`,"std/bytes.s":`{std/bytes.s  Byte strings use hex pairs. Operations use byte offsets.
 Each primitive preserves earlier operands and returns a value with ow
 set or a diagnostic with ow clear. Integers use little endian order.} //
0 \\( _bytes.s~ 1 \\= \\) <-?
0 \\( 1 _bytes.s#
std/core.s.
{1 \\( _bo \\to_hex {~_bo~} \\)} 'asbytes' ><
{1 \\( _bo \\from_hex {~_bo~} \\)} 'astext' ><
{1 \\( _bo \\byte_len {~_bo~} \\)} 'bytelen' ><
{1 \\( _bo \\byte_crc {~_bo~} \\)} 'crc32' ><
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
{3 \\( _bo \\byte_publish {~_bo~} \\)} 'publishbytes' ><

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
`,"std/core.s":`{std/core.s  stack words, line arithmetic, conditions, quotations, loops} //
0 \\( _core.s~ 1 \\= \\) <-?
0 \\(  1 _core.s#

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
{0 \\( _fkeys \\l- _fvalues \\l- 0 _fn# 0 _findex# 0 _fcursor# \\)} '_fclear' ><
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
{_dbleaves~ dec _fhi# 6 _fchild \\&&&
 _dbends _flo~ _fupper \\[l] _fupper~ _fhi#
 _flo~ 0 gt {_dbends _flo~ dec _flower \\[l] _flower~ _flo#} when} '_froute' ><
{0 _flo# _fn~ _fhi# _findex~ 1 eq {_froute} when 12 _fstep \\&&& 0 _ffound#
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
{{~_fkey~} _fkeys _flo~ \\l= {~_fval~} _fvalues _flo~ \\l=} '_fset' ><
{_ffound~ 0 eq {_fn~ _fwide~ 3076 mul 1019 add ge {{page-full} _ffail} {_finsert} if} when
 _fgood {0 _findex# 0 _fcursor# _fset} when} '_fupsert' ><
{2 \\( _fstart _fval@ _fseek _fgood
 {{~_fval~} bytelen _fvl@ {{~_fvl~} _fwide~ 64535 mul 1000 add gt {{value-too-long} _ffail}
 {{~_fval~} 0 {~_fvl~} bytepart _fval@ _fupsert} if} {{invalid-value} _ffail} if} when _fgood \\)} 'flatputb' ><
{2 \\( asbytes swap asbytes swap flatputb \\)} 'flatput' ><
{_flo~ n~ add _fto# _fto~ inc _ffrom# _fshift} _fleft$
{0 _findex# 0 _fcursor# _fn: _fn~ _flo~ sub _fleft \\&&& _fkeys \\-l _fvalues \\-l} '_fremove' ><
{1 \\( _fstart _fseek _fgood {_ffound~ 1 eq {_fremove} {{missing} _ffail} if} when _fgood \\)} 'flatdelb' ><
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
{_fvar _fks# _fks~ _fp~ add 1000 gt {_fcorrupt} when
 _fks~ _ftake _fsuf@ {~_fpre~~_fsuf~} _fk@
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
{_dbout \\l _dbpg~ _dbid _dbpid@
 {~_dbchecks~~_dbpid~~_dbcrc~} _dbchecks@
 _dbcount; _dbpg~ 2 add _dbpg# _dbcount~ 64 gt {_dbfull} when} '_dbemit' ><

{Overflow chains hold literal record bytes including tag zero.} //
{_dbremain~ 4072 min _dbtake#
 _dbremain~ _dbtake~ sub _dbremain#
 _dbremain~ 0 gt {_dbpg~ 2 add} {0} if _dbid _dblink@
 {~_dbrec~} _dboff~ _dbtake~ bytepart _dbchunk@
 {~_dblink~~_dbchunk~} 04 _dbseal _dbemit
 _dboff~ _dbtake~ add _dboff#} '_dbchunkwrite' ><
{_dbpg~ _dbid _dbhead@ _dbsize~ _dbid _dblength@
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
 _dbsuffix~ var14 _dbvarwidth@ {~_dbk~} _dbprefix~ _dbsuffix~ bytepart _dbpart@
 _dbpos~ le16 _dbentry@ {~_dbdir~~_dbentry~} _dbdir@
 {~_dbvarwidth~~_dbpart~~_dbv~} _dbrow@
 {~_dbbody~~_dbrow~} _dbbody@ {~_dbrow~} bytelen _dbpos~ add _dbpos#} _dbpack$
{_dbend~ _dbfirst~ sub _dbn# 0 _dbprefix# {} _dbpre@
 _dbn~ 1 gt {_dbcommon} when
 _dbbranch~ 1 eq {{~_dbkid0~} _dbextra@ 0b _dbtype@} {{} _dbextra@ 0a _dbtype@} if
 _dbn~ 2 mul 3 add _dbprefix~ add _dbbranch~ 8 mul add _dbpos#
 {} _dbbody@ {} _dbdir@ _dbn~ _dbpack \\&&&
 0 _dbsplit# _dbpos~ 4080 gt {1 _dbsplit# _dbbranch~ 0 eq {_dbfull} when}
 {_dbprefix~ le8 _dbplen@ _dbn~ le16 _dbnum@
 {~_dbplen~~_dbnum~~_dbextra~~_dbpre~~_dbdir~~_dbbody~} {~_dbtype~} _dbseal _dbemit} if} '_dbnode' ><
{_dbpg~ _dbid _dbchild@
 _dbleaves~ 0 eq {{~_dbchild~} _dbkid0@ _dbpg~ _dbroot#}
 {_fnewk _dbfirst~ _dbmin \\[l] {~_dbmin~} _dbsep \\l {~_dbchild~} _dbkids \\l} if
 _dbend~ _dbends \\l _dbleaves; _dbnode _dbend~ _dbfirst# 3 _dbused#} '_dbleaf' ><
{_fnewk n~ _dbk \\[l] _dbvals n~ _dbv \\[l]
 {~_dbk~} bytelen {~_dbv~} bytelen add 4 add _dbcost#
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
{{_fnewk} _dbkeylist@ {_dbvals} _dbvallist@
 0 _dbbranch# 0 _dbfirst# 0 _dbend# 3 _dbused# 0 _dbleaves#
 0 _findex# _dbends \\l- _dbsep \\l- _dbkids \\l- _dbvals \\l-
 _dbtotal~ _dbencodeone \\&&& _fgood {_dbtotal~ _dbfitone \\&&&} when
 _fgood {_dbleaf} when
 _fgood {_dbleaves~ 1 gt {_dbparents} when} when} '_dbtree' ><

{Packed profile. Group values by descending size so smaller records
 can borrow any matching range in data already stored. One segment
 per pooled value. REFS counts every chunk touched, even on reuse.} //
{0 _arlen# 0 _arroot# 0 _arrefs# 0 _archunks# 0 _arsaved#
 {} _arbuf@ _arrows \\l- _arcounts \\l- _arids \\l- _arpages \\l- _arhits \\l-} '_arinit' ><
{_arfrom~ n~ add _ari# _arcounts _ari~ _arc \\[l]
 _arc~ inc _arcounts _ari~ \\l=} _artouch$
{_aroff~ _aroff~ 4080 mod sub 4080 div _arfrom#
 _aroff~ _arsize~ add dec _arlast#
 _arlast~ _arlast~ 4080 mod sub 4080 div _arfrom~ sub inc _artouch \\&&&} '_arcount' ><
{_arlen~ _aroff# _arlen~ _arsize~ add _arlen#
 _arlen~ 248880 gt {_dbfull}
 {{~_arbuf~~_arval~} _arbuf@} if} '_arappend' ><
{{~_arbuf~} {~_arval~} findbytes _aroff#
 _arlogical~ _arsize~ add _arlogical# _arlogical~ 4194304 gt {_dbfull} when
 _aroff~ 0 lt {_arappend} {_arsaved~ _arsize~ add _arsaved#} if
 _fgood {_arsize~ var21 _arwidth@ _aroff~ var21 _araddr@
 {01~_arwidth~01~_araddr~~_arwidth~04} _arrows _aritem~ \\l=
 _arcount} when} '_arstore' ><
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
{0 _arlogical# _dbtotal~ _arempty \\&&& 61 _arzero \\&&&
 4080 65536 _arclass 1000 4080 _arclass 256 1000 _arclass
 _fgood {_arlen~ 0 gt {_arwrite} when} when} '_arplan' ><

{One commit-list page covers this bounded snapshot.} //
{_dbtx~ _dbid _dbt@ _dbcount~ le32 _dbentries@
 {0000000000000000~_dbt~~_dbentries~~_dbchecks~} 08 _dbseal _dbout \\l
 _dbpg~ _dbid _dblist@ _dbpg~ inc _dbid _dbpages@
 _dbroot~ _dbid _dbr@ _dbtotal~ _dbid _dbitems@
 _arlen~ _dbid _arbytes@ _arroot~ _dbid _artable@ _arrefs~ _dbid _arrefsroot@
 {464c4154534442320b00000000100000~_dbt~~_dbpages~~_arbytes~~_dbitems~~_dbr~~_artable~~_arrefsroot~} 152 padbytes _dbhdr@
 {~_dbhdr~0100000000000000} 184 padbytes _dbhdr@
 {~_dbhdr~~_dblist~} 01 _dbseal _dbmeta@} '_dbfinish' ><
{_dbinit _arinit _arpack~ 1 eq {_arplan} when _fgood {_dbtree} when _fgood {_dbfinish} when} '_dbbuild' ><
{_fkeys n~ _dbk \\[l] _fvalues n~ _dbv \\[l]
 {~_dbk~} _fnewk \\l {~_dbv~} _fnewv \\l} _dbcopy$
{_fnewk \\l- _fnewv \\l- _fn~ _dbtotal# _fn~ _dbcopy \\&&&} '_dbsnapshot' ><
{0 \\( flatnew 1 _fwide# 0 _dbtxn# 0 _dbkeep# 0 _dbpool# 0 _dbsaving# _fgood \\)} 'flatdbnew' ><

{0 \\( flatdbnew 1 _dbpool# _fgood \\)} 'flatdbpacked' ><
{0 \\( _fstart _fwide~ 1 eq {1 _dbpool#} {{use-flatdbnew} _ffail} if _fgood \\)} 'flatdbpack' ><
{0 \\( _fwide~ 1 eq {_dbsaving~} {0} if \\)} 'flatdbsaved' ><
{_arsaved~ _dbsaving# _arpack~ _dbpool#} '_ardone' ><
{Keep only the preceding snapshot and the new one. The file is
 published under the same compare-and-replace lock as a single leaf.} //
{n~ 2 lt {{~_dbmeta~}} {_dbout _dbindex~ _dbpage \\[l] _dbindex; {~_dbpage~}} if} '_dbfresh' ><
{n~ _dbkeep~ lt {{~_fbase~} n~ 4096 mul 4096 bytepart} {{} 4096 padbytes} if} '_dbold' ><
{n~ 2 mod _dbslot~ eq {_dbfresh} {_dbold} if _dbpage@
 {~_dbfile~~_dbpage~} _dbfile@} _dbmerge$
{0 _dbindex# {} _dbfile@ _dbpg~ inc _dbkeep~ max _dbmerge \\&&&
 {~_fwhere~} {} same {{~_dbfile~} _fbase@} {{~_dbfile~} _fwrite} if
 _fgood {_dbleaves~ 1 gt {1 _findex#} when _ardone _dbtx~ _dbtxn# _dbpg~ inc _dbkeep#} when} '_dbpublish' ><
{_fstart _fwide~ 1 ne {{use-flatdbnew} _ffail} when
 _dbtxn~ 4294967295 ge {{transaction-limit} _ffail} when
 _fgood {_dbtxn~ inc _dbtx# _dbtx~ 2 mod _dbslot# _dbpool~ _arpack# _dbsnapshot _dbbuild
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
{{~_dbm~} 4 28 bytepart {010000000000000000000000464c4154534442320b00000000100000} differ {_dbforeign} when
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
{_dbcur~ _dbread _dbover@
 _dbrest~ 4072 min _dbamount#
 {~_dbover~} 24 _dbamount~ bytepart _dbpiece@
 {~_dbdata~~_dbpiece~} _dbdata@
 _dbcur~ 2 add _dbcur# _dbrest~ _dbamount~ sub _dbrest#} '_dbpiecein' ><
{4 _ftake levalue _dbrest# 4 _ftake drop
 4 _ftake levalue _dbcur# 4 _ftake drop
 _dbrest~ 1000 le {_dbbad} when _dbrest~ 65536 gt {_dbbad} when
 {} _dbdata@ {_fgood {_dbrest~ 0 gt} when} {_dbpiecein} while} '_dbfollow' ><
{Read the address from one tag-1 segment. Re-encoding checks the
 declared count, length, orientation, offsets and reference tables.} //
{{~_dbdata~} _arpos~ _arfield~ add 1 bytepart levalue 128 ge
 {_arfield;} when} '_armore' ><
{0 _arfield# _armore _arfield~ 1 eq {_armore} when _arfield;
 {~_dbdata~} _arpos~ _arfield~ bytepart unvar21 _arvalnum@
 {{~_arvalnum~}} {_dbbad 0} if} '_arnum' ><
{1 _arpos# _arnum _arsize# _arfield~ 2 add _arpos# _arnum _aroff#
 _arsize~ 256 lt {_dbbad} when _arsize~ 65535 gt {_dbbad} when
 _arlogical~ _arsize~ add _arlogical# _arlogical~ 4194304 gt {_dbbad} when
 _fgood {{~_arbuf~} _aroff~ _arsize~ bytepart _fv@ {_dbbad} unless} when} '_arsegment' ><
{n~ 2 mul 2 add _dbslot~ add _dbread 16 4080 bytepart _archunk@
 {~_arbuf~~_archunk~} _arbuf@} _archunkin$
{0 _arskip# 0 _arlogical# {} _arbuf@
 {~_dbm~} 48 4 bytepart levalue _arlen# 0 _arpack#
 _arlen~ 0 gt {1 _arpack#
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
 _dbtotal~ _fnum~ add _dbtotal#} when} '_dbleafin' ><
{_fgood {n~ _arskip~ add 2 mul 2 add _dbslot~ add _dbread _fraw@
 {~_fraw~} 4 1 bytepart 0a same {_dbleafin} when} when} _dbextract$
{_fgood {_dbout n~ _dbtest \\[l] n~ 2 mul 2 add _dbslot~ add _dbread
 {~_dbtest~} differ {_dbbad} when} when} _dbverify$
{_fnewk \\l- _fnewv \\l- 0 _dbtotal# 1 _freading#
 _arload _fgood {_dbspan~ _arskip~ sub _dbextract \\&&&} when 0 _freading#
 _fgood {_dbbuild} when
 _fgood {{~_dbmeta~} {~_dbm~} differ {_dbbad} when} when
 _fgood {_dbcount~ inc _dbverify \\&&&} when} '_dbdecode' ><
{_fstart _dbtx~ 2 mod _dbslot# _dbslot~ _dbread _dbm@
 {~_dbm~} 40 4 bytepart levalue _dbsizein#
 _dbsizein~ _dbextent~ gt {_dbbad} when
 _dbsizein~ _dbslot~ sub 3 sub _dbspan#
 _dbspan~ 2 lt {_dbbad} when _dbspan~ 128 gt {_dbbad} when
 _dbspan~ 2 mod 0 ne {_dbbad} when
 _fgood {_dbspan~ 2 div _dbspan# _dbdecode} when} '_dbtry' ><
{0 _dbversion _dbeven# 1 _dbversion _dbodd#
 _dbeven~ 2 mod 0 ne {0 _dbeven#} when
 _dbodd~ 2 mod 1 ne {0 _dbodd#} when
 _dbeven~ _dbodd~ max _dbtx#
 _fgood {_dbtx~ 0 gt {_dbtry
 _fgood {} {_dbeven~ _dbodd~ min _dbtx# _dbtx~ 0 gt {_dbtry} when} if} {_dbbad} if} when} '_dbchoose' ><
{_dbinput@ _fstart {~_dbinput~} bytelen _dblen@
 {{~_dblen~} 4096 mod 0 ne {_dbbad} when
 {~_dblen~} 4096 div _dbextent# _dbextent~ 5 lt {_dbbad} when
 _dbextent~ 132 gt {_dbbad} when} {_dbbad} if
 _fgood {{~_dbinput~} 0 {~_dblen~} bytepart _dbinput@ _dbchoose} when _fgood {_fclear 1 _fwide# _dbtotal~ _fn# _fn~ _finstall \\&&&
 _dbleaves~ 1 gt {1 _findex#} when _ardone _dbtx~ _dbtxn# _dbpg~ inc _dbkeep# {~_dbinput~} _fbase@} when _fgood} '_dbload' ><
{0 \\( _fstart _fwide~ 1 eq {{~_fbase~} {} differ} when
 {{~_fbase~}} {{no-checkpoint} _ffail {}} if _fgood \\)} 'flatdbimage' ><
{1 \\( _dbload {{} _fpath@} when _fgood \\)} 'flatdbload' ><
{1 \\( _fwhere@ _fstart {~_fwhere~} 0 0 readbytes
 {_dbload {{~_fwhere~} _fpath@} when} {_ffail} if _fgood \\)} 'flatdbopen' ><
{0 \\( _fwide~ 1 eq
 {_dbtxn~ 0 eq {_dbpool~ 1 eq {flatdbpacked} {flatdbnew} if} {{~_fbase~} _dbload} if}
 {{use-flatrollback} _ffail} if _fgood \\)} 'flatdbrollback' ><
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
`};window.S={Rt:D,LIB:ht,CMD_WORDS:ot};})();
