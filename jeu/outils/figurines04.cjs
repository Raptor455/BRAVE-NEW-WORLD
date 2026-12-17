'use strict';
// Planches de la revue, à partir des seuls dessins de la campagne BNW.
const {ouvrir,sortie}=require('./campagne.cjs');
const fs=require('node:fs'),path=require('node:path');
ouvrir(async api=>{
  // Le Saint-Empire est neutre en 1607. L'ivoire est propre à la revue.
  for(const pays of ['fra','esp','ang','emp']){
    const images=await api.ev(`(()=>{
      const pays='${pays}',couleur=pays==='emp'?'#eee4c9':'#'+FAC[pays].c.slice(0,3).map(v=>v.toString(16).padStart(2,'0')).join(''), taille=160;
      const groupes=[
        ['infanterie','mousquet','inf',['rang','rang','rang','rang']],
        ['piquiers','piquiers','inf',['rang','rang','rang','rang']],
        ['livrees','mousquet','inf',['officier','tambour','fifre','enseigne']],
        ['cuirassiers','cuirass','cav',['','','','','officier']],
        ['legers','chevleg','lcav',['','','','','officier']]
      ];
      return groupes.map(([nom,type,k,emplois])=>{
        const c=document.createElement("canvas"), cheval=k!=='inf';
        c.width=17*taille;c.height=emplois.length*taille;
        const g=c.getContext("2d");
        emplois.forEach((poste,i)=>{
          for(let j=0;j<=16;j++){
            const phase=cheval?(j===16?-1:32+j):(j===16?0:17+j);
            const habit=cheval&&poste==='officier'?{habit:couleur,echarpe:({fra:'#ffca60',esp:'#a62525',ang:'#fff0d6',emp:'#272531'})[pays],passement:'#e1b364',plumeChef:'#fff1cf'}:null;
            const im=miniature1607(type,couleur,k,phase,cheval?i%4:[0,1,2,4][i],0,poste,false,j,habit);
            g.save();
            g.translate(j*taille,i*taille);
            const x=cheval?0:-6.4,w=taille-2*x;
            // Lisibilité des traits fins sur la prairie, sans redessiner les habits.
            if(poste==='rang'){
              g.save();
              g.beginPath();g.rect(0,0,160,70);g.clip();
              g.shadowColor='#241c20';g.shadowBlur=1.3;
              for(const dx of [-1.6,1.6]){
                g.shadowOffsetX=dx;g.drawImage(im,x,0,w,taille);
              }
              g.restore();
            }
            g.drawImage(im,x,0,w,taille);
            if(type==='mousquet' && poste==='rang'){
              // Silhouette peinte, dessinée dans le repère de la figurine BNW.
              const trait=(c,l,...pts)=>{
                g.strokeStyle=c;g.lineWidth=l;g.beginPath();
                for(let n=0;n<pts.length;n+=2)g.lineTo(pts[n],pts[n+1]);
                g.stroke();
              };
              g.save();
              g.lineJoin='round';g.lineCap='round';
              g.translate(83,96);g.rotate(.45);
              trait('#251b22',6,0,-45,0,28);
              trait('#605a58',3.5,0,-45,0,1);
              trait('#dfd1af',1.2,-1,-44,-1,-7);
              for(const y of [-43,-25,-10])trait('#25202a',3,-2,y,2,y);
              const bois=new Path2D('M-2 -23 L2 -23 L3 6 Q1 13 5 20 L7 31 L-3 33 L-5 19 L-2 10 Z');
              g.lineWidth=2.6;g.strokeStyle='#281c20';g.stroke(bois);
              g.fillStyle='#8d4829';g.fill(bois);
              trait('#e8a85d',1.7,-1,-21,-1,9,-3,20,-1,30);
              trait('#302127',3,-4,31,6,30);
              trait('#d2ad6a',2,-3,30,5,29);
              trait('#39222a',6,-2,3,3,2);
              trait('#d3b097',3,-2,2,3,1);
              trait('#4e3028',6,-2,-6,3,-6);
              trait('#dfa470',3.5,-2,-6,3,-6);
              g.restore();
            }
            if(type==='piquiers'){
              // Réserver un bord transparent et fermer la silhouette coupée par la tuile native.
              const bande=g.getImageData(j*taille,i*taille+14,taille,1).data;
              let somme=0,poids=0;
              for(let u=0;u<taille;u++){
                const a=bande[u*4+3];
                somme+=(u+.5)*a;poids+=a;
              }
              if(!poids)throw Error('Silhouette de piquier absente');
              const milieu=somme/poids;
              g.clearRect(0,0,taille,12);
              g.translate(milieu,0);
              g.beginPath();g.moveTo(0,2);g.lineTo(4,10);g.lineTo(0,16);g.lineTo(-4,10);g.closePath();
              g.lineWidth=1.6;g.strokeStyle='#2e2830';g.fillStyle='#eee4c9';g.fill();g.stroke();
              g.beginPath();g.moveTo(0,4);g.lineTo(3,10);g.lineTo(0,14);g.fillStyle='#85919c';g.fill();
            }
            g.restore();
          }
        });
        return [nom,c.toDataURL("image/png").split(",")[1]];
      });
    })()`);
    for(const [nom,bits] of images)fs.writeFileSync(path.join(sortie,(pays==='fra'?'':pays+'-')+nom+'.png'),Buffer.from(bits,'base64'));
  }
}).catch(e=>{console.error(e);process.exitCode=1});
