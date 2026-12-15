// An original eight-bar synth loop at 120 BPM.
const fs=require('fs'),n=44100*16,b=Buffer.alloc(44+n*4);
b.write('RIFF');b.writeUInt32LE(36+n*4,4);b.write('WAVEfmt ',8);
[16,131073,44100,176400,1048580].forEach((v,i)=>b.writeUInt32LE(v,16+i*4));
b.write('data',36);b.writeUInt32LE(n*4,40);
const sin=v=>Math.sin(2*Math.PI*v);
let seed=82,last=0;
for(let i=0;i<n;i++){
 let t=i/44100,step=Math.floor(t*8),bar=Math.floor(t/2),j=step%16;
 let s=t%0.125,u=t%.5,q=t%1,h=t%.25;
 let base=[110,87.307,130.81,98][bar%4],f=base*[2,3,4,6,2,4,2.3784,3][(step+bar*3)%8];
 seed=(seed*16807)%2147483647;
 let r=seed/1073741824-1,noise=(r-last)*.5;last=r;
 let kick=.63*sin(53*u+3.4*(1-Math.exp(-u*51)))*Math.exp(-u*12);
 let bass=.3*sin(base*.5*u)*Math.exp(-u*5)*(1-Math.exp(-u*46));
 let snare=q>.5?.34*(noise+sin(183*q)*.31)*Math.exp(-16*(q-.5)):0;
 let hat=noise*(j%4==2?.19:.09)*Math.exp(-s*92);
 let key=.24*(sin(f*s)+.32*sin(f*2*s))*Math.exp(-36*s)*(1-Math.exp(-s*970));
 if([1,4,7,9,13].includes(j)) key*=.14;
 if(bar===3||bar===7){if(j>=8){bass=0;kick=0;snare=0;hat*=.5;}}
 for(let ch=0;ch<2;ch++){
   let x=kick+bass+snare+hat+key*(ch==step%2?1:.63);
   b.writeInt16LE(Math.round(24000*Math.tanh(x*1.35)*Math.min(1,(16-t)*50)),44+i*4+2*ch);
 }
}
fs.writeFileSync(require('path').join(__dirname,'Neon Loop.wav'),b)
