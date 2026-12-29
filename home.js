'use strict';
const byId = id => document.getElementById(id);
const buttons = document.querySelectorAll('.sets button');
function updateCount() {
  if (!byId('done')) return;
  const count = [...buttons].filter(b=>b.getAttribute('aria-pressed')==='true').length;
  byId('done').value=count;
  byId('result').textContent=count+' / 3 '+(document.documentElement.lang==='fi'?'sarjaa tehty':'sets complete');
}
buttons.forEach(btn=>btn.onclick=()=>{
  btn.setAttribute('aria-pressed',String(btn.getAttribute('aria-pressed')!=='true'));
  updateCount();
});
const choices=document.querySelectorAll('.choices button');
choices.forEach(selected=>selected.onclick=()=>{
  choices.forEach(btn=>{
    byId(btn.dataset.id).hidden=btn!==selected;
    btn.setAttribute('aria-pressed',String(btn===selected));
  });
});
function language(lang){
  document.documentElement.lang=lang;
  const en=lang==='en';
  document.querySelectorAll('[data-en]').forEach(n=>{
    n.dataset.fi ??= n.textContent;
    n.textContent = en ? n.dataset.en : n.dataset.fi;
  });
  if (choices.length) document.querySelector('.choices').ariaLabel=en?'Coaching':'Valmennus';
  if (byId('done')) byId('done').ariaLabel=en?'Sets':'Sarjat';
  byId('lang').textContent=en?'FI':'EN';
  byId('lang').ariaLabel=en?'Suomi':'English';
  updateCount();
}
const key='strenghtbyelias-language';
let lang='fi';
try{if(localStorage.getItem(key)==='en')lang='en';}catch{}
language(lang);
byId('lang').onclick=()=>{
  lang=lang==='en'?'fi':'en';
  language(lang);
  try{localStorage.setItem(key,lang);}catch{}
};
