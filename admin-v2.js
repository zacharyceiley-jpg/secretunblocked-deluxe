(function(){
  const config=[
    {id:"overview",label:"Overview",icon:"⌂",desc:"Your Deluxe platform at a glance."},
    {id:"users",label:"Users",icon:"♙",desc:"Accounts, roles, user messages and recent activity."},
    {id:"user-info",label:"User Info",icon:"◎",desc:"Search individual accounts and review their activity and playtime."},
    {id:"games",label:"Games",icon:"▣",desc:"Review the game catalogue and manage seasonal releases."},
    {id:"community",label:"Community",icon:"▤",desc:"Community safety tools and recent conversations."},
    {id:"moderation",label:"Moderation",icon:"⬡",desc:"Review user reports, account restrictions and moderation actions."},
    {id:"currency",label:"Delubux",icon:"◈",desc:"Manage balances and platform currency."},
    {id:"themes",label:"Themes",icon:"◐",desc:"Gift and manage exclusive theme rewards."},
    {id:"storage",label:"Image Storage",icon:"▧",desc:"Manage Deluxe image hosting and migration."},
    {id:"maintenance",label:"Maintenance",icon:"⏱",desc:"Temporarily pause new sign-ins without changing user accounts."}
  ];
  function categoryFor(title){
    const t=title.toLowerCase();
    if(t.includes("maintenance"))return "maintenance";
    if(t.includes("user information"))return "user-info";
    if(t.includes("word filter")||t.includes("recent messages")||t.includes("friend chat")||t.includes("all chat")||t.includes("chat messages"))return "community";
    if(t.includes("suspensions")||t.includes("bans")||t.includes("reports"))return "moderation";
    if(t.includes("game of the day")||t.includes("daily feature")||t.includes("all games")||t.includes("game catalogue")||t.includes("seasonal bundle")||t.includes("games"))return "games";
    if(t.includes("delubux")||t.includes("currency"))return "currency";
    if(t.includes("theme"))return "themes";
    if(t.includes("image storage"))return "storage";
    if(t.includes("publisher access")||t.includes("special ranks")||t.includes("recent users")||t.includes("message a user"))return "users";
    return "users";
  }
  window.initDeluxeAdminV2=function(){
    const dashboard=document.getElementById("adminDashboard");
    if(!dashboard||dashboard.dataset.adminV2Ready==="1")return;
    dashboard.dataset.adminV2Ready="1";
    const original=[...dashboard.children];
    const shell=document.createElement("div");shell.className="admin-v2-nav";shell.setAttribute("aria-label","Admin navigation");
    shell.innerHTML='<div class="admin-v2-brand"><span class="admin-v2-brand-mark">⬡</span><span><strong>DELUXE ADMIN</strong><small>CONTROL CENTRE · 3.0</small></span></div><div class="admin-v2-nav-label">Workspace</div>';
    const main=document.createElement("div");main.className="admin-v2-main";
    const panels={};
    config.forEach((item,index)=>{
      const panel=document.createElement("section");panel.className="admin-v2-panel"+(index===0?" active":"");panel.dataset.adminPanel=item.id;
      panel.innerHTML='<div class="admin-v2-heading"><div><p class="eyebrow">ADMINISTRATION / '+item.label.toUpperCase()+'</p><h2>'+item.label+'</h2><p>'+item.desc+'</p></div></div>';
      panels[item.id]=panel;main.appendChild(panel);
      const button=document.createElement("button");button.type="button";button.className="admin-v2-tab";button.dataset.adminTab=item.id;button.setAttribute("aria-selected",index===0?"true":"false");
      button.innerHTML='<span class="admin-v2-tab-icon">'+item.icon+'</span><span>'+item.label+'</span>';
      button.addEventListener("click",()=>select(item.id));shell.appendChild(button);
    });
    function select(id){
      Object.entries(panels).forEach(([key,panel])=>panel.classList.toggle("active",key===id));
      shell.querySelectorAll("[data-admin-tab]").forEach(btn=>btn.setAttribute("aria-selected",btn.dataset.adminTab===id?"true":"false"));
    }
    const nodes=original.filter(node=>node.nodeType===1);
    let active="overview";
    nodes.forEach(node=>{
      if(node.classList.contains("section-heading")){
        const heading=node.querySelector("h2")?.textContent||"";
        active=categoryFor(heading);
      } else if(node.matches(".feature-grid")){
        active="overview";
      } else if(active==="overview" && node.matches(".feature") && /image storage/i.test(node.textContent)){
        active="storage";
      }
      panels[active].appendChild(node);
    });
    dashboard.replaceChildren(shell,main);
    dashboard.querySelectorAll(".admin-v2-panel").forEach(panel=>{
      if(!panel.children.length)panel.innerHTML+='<div class="admin-v2-empty">No tools are available in this section yet.</div>';
    });
  };
})();
