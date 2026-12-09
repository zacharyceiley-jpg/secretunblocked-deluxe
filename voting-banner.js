(()=> {
  const style=document.createElement("style");
  style.textContent="#deluxe-vote-reminder{position:sticky;top:0;z-index:9998;display:none;align-items:center;justify-content:center;gap:12px;padding:10px 16px;background:linear-gradient(110deg,#252f55,#171d31);color:#fff;border-bottom:1px solid #9eafff66;font:600 14px system-ui}#deluxe-vote-reminder a{background:#b8c5ff;color:#11182c;padding:8px 14px;border-radius:9px;text-decoration:none;font-weight:800}";
  document.head.appendChild(style);

  // Reuse Deluxe's one and only auth client. Never create another client against
  // the same localStorage refresh token.
  const db=window.deluxeSupabase;
  if(!db)return;

  let checking=false,queued=false;
  function getBar(){
    let bar=document.getElementById("deluxe-vote-reminder");
    if(!bar){
      bar=document.createElement("div");
      bar.id="deluxe-vote-reminder";
      bar.innerHTML='<span>🗳️ Annual Deluxe voting is open — you haven’t voted yet.</span><a href="voting.html">Vote now</a>';
      document.body.prepend(bar);
    }
    return bar;
  }
  async function check(){
    if(checking){queued=true;return;}
    checking=true;
    const bar=getBar();
    try{
      const {data:{user},error:userError}=await db.auth.getUser();
      if(userError||!user){bar.style.display="none";return;}
      const now=new Date().toISOString();
      const {data:event,error:eventError}=await db.from("deluxe_vote_events")
        .select("id,status,opens_at,closes_at")
        .eq("status","open").lte("opens_at",now).gt("closes_at",now)
        .order("created_at",{ascending:false}).limit(1).maybeSingle();
      if(eventError||!event){bar.style.display="none";return;}
      const {data:votes,error:voteError}=await db.from("deluxe_votes")
        .select("id").eq("event_id",event.id).eq("user_id",user.id).limit(1);
      bar.style.display=!voteError&&!votes?.length?"flex":"none";
    }catch(error){
      console.warn("Annual voting reminder check failed:",error);
      bar.style.display="none";
    }finally{
      checking=false;
      if(queued){queued=false;check();}
    }
  }
  function start(){check();}
  if(document.readyState==="loading")document.addEventListener("DOMContentLoaded",start,{once:true});
  else start();

  db.auth.onAuthStateChange((event)=>{
    if(event==="SIGNED_IN"||event==="SIGNED_OUT"||event==="USER_UPDATED"){
      setTimeout(check,0);
    }
  });
})();