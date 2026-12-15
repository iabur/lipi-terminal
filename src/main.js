// Default WKWebView zoom uses one CSS pixel per AppKit point.
const fontSize=window.lipiPoints || 18;
const theme={
  "background": "#fafafa",
  "foreground": "#101010",
  "cursor": "#000000",
  "cursorAccent": "#ffffff",
  "selectionBackground": "#b3d7ff",
  "selectionForeground": "#000000",
  "black": "#14191e",
  "red": "#b43c2a",
  "green": "#00c200",
  "yellow": "#c7c400",
  "blue": "#2744c7",
  "magenta": "#c040be",
  "cyan": "#00c5c7",
  "white": "#c7c7c7",
  "brightBlack": "#686868",
  "brightRed": "#dd7975",
  "brightGreen": "#58e790",
  "brightYellow": "#ece100",
  "brightBlue": "#a7abf2",
  "brightMagenta": "#e17ee1",
  "brightCyan": "#60fdff",
  "brightWhite": "#ffffff"
};
const t=new Terminal({allowProposedApi:true,fontFamily:'"MesloLGS NF", "Noto Sans Bengali", monospace',fontSize,lineHeight:1.35,scrollback:10000,theme});
const box=document.querySelector('#term');
t.open(box);

// Codex sends absolute cursor positions using different widths from macOS zsh.
// Observe its focus-reporting and synchronized updates in parser order.
let focusReports=false;
window.codexWidths=false;
for(const final of ['h','l']){
 t.parser.registerCsiHandler({prefix:'?',final},params=>{
   if(params.includes(2031))window.claudeWidths=final==='h';
   if(params.includes(1004)){
     if(final==='l')window.claudeWidths=false;
     focusReports=final==='h';
     if(!focusReports)window.codexWidths=false;
   }
   if(focusReports && final==='h' && params.includes(2026))window.codexWidths=true;
   return false;
 });
}
t.registerCharacterJoiner(line=>Array.from(
 line.matchAll(/[\u0980-\u09ff\u200c\u200d]+(?: [\u0980-\u09ff\u200c\u200d]+)*(?:["'”’»›,.;:!?।॥…)}\]]+|[ \u00a0]{0,4}[–—-](?=\s*$))?/gu),
 m=>[m.index,m.index+m[0].length]));
const send=v=>webkit.messageHandlers.pty.postMessage(v);
t.onData(send);
function fit(){
 const {width,height}=t._core._renderService.dimensions.css.cell;
 if(!width||!height)return;
 t.resize(Math.max(2,Math.floor((box.clientWidth-16)/width)),Math.max(1,Math.floor(box.clientHeight/height)));
 send([t.cols,t.rows]);
}
new ResizeObserver(fit).observe(box);
function output(data){t.write(Uint8Array.from(atob(data),c=>c.charCodeAt(0)))}

// For prose, shape the entire phrase together, even when the client
// moves to a new column for each word or changes style on the spaces.
const metrics=document.createElement('canvas').getContext('2d');
const prose=/^[\u0980-\u09ff\u200c\u200d\u0964\u0965\s,.:;?!'"“”‘’()–—-]+$/u;
window.layoutBangla=(spans,cellWidth,columns)=>{
 if(!spans.some(s=>s.bnStart!==undefined))return spans;
 const result=[];
 for(let i=0;i<spans.length;){
   const first=spans[i];
   if(first.bnStart===undefined || !prose.test(first.textContent) ||
      first.classList.contains('xterm-cursor')){result.push(first);i++;continue}
   let last=i;
   for(let k=i+1;k<spans.length;k++){
     const next=spans[k];
     if(!prose.test(next.textContent)||next.classList.contains('xterm-cursor')||
        next.style.backgroundColor||next.className.includes('xterm-bg-')||
        /[ \u00a0]{5}/.test(next.textContent))break;
     if(next.bnStart!==undefined)last=k;
   }
   // Include separately styled closing punctuation in the shaped phrase.
   // Count its original cells so following text and the cursor stay aligned.
   let suffix=0, end=spans[last].bnEnd, pending=0;
   for(let k=last+1;k<spans.length;k++){
     const p=spans[k], value=p.textContent;
     if(p.classList.contains('xterm-cursor') || p.style.backgroundColor ||
        p.className.includes('xterm-bg-'))break;
     if(!value.trim()){
       pending+=value.length;
       if(pending>4)break;
       continue;
     }
     const closing=/^["'”’»›,.;:!?।॥…)}\]]+$/u.test(value);
     const dash=/^[ \u00a0]{0,4}[–—-]$/u.test(value) &&
       spans.slice(k+1).every(s=>!s.textContent.trim());
     if(!(closing && pending===0) && !dash)break;
     end+=pending+value.length;
     pending=0;
     suffix=k-last;
   }
   const parts=spans.slice(i,last+1+suffix);
   const tail=spans.slice(last+1+suffix).every(s=>!s.textContent.trim()&&!s.classList.contains('xterm-cursor'));
   const width=((tail?columns:end)-first.bnStart)*cellWidth;
   const run=document.createElement('span');
   Object.assign(run.style,{display:'inline-block',width:width+'px',verticalAlign:'top',
     fontFamily:'"Noto Sans Bengali"',letterSpacing:'normal',whiteSpace:'nowrap',wordSpacing:'1px'});
   for(const part of parts){
     part.textContent=part.textContent.replace(/\u00a0/g,' ');
     Object.assign(part.style,{display:'inline',width:'auto',letterSpacing:'normal',fontStyle:'normal',fontFamily:'inherit'});
     run.appendChild(part);
   }
   // Keep following English text and the shell cursor on their own cells.
   const text=run.textContent.replace(/ +/g,' ');
   metrics.font=(parts.some(p=>p.classList.contains('xterm-bold'))?'bold ':'')+fontSize+'px "Noto Sans Bengali"';
   const needed=metrics.measureText(text).width+(text.match(/ /g)||[]).length;
   if(needed>width && width>0){
     run.style.wordSpacing='normal';
     run.style.fontSize=(fontSize*width/needed).toFixed(2)+'px';
   }
   result.push(run);
   i=last+1+suffix;
 }
 return result;
};

t.focus();fit();
