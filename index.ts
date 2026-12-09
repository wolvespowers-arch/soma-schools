import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
const respond=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json"}});
Deno.serve(async(req)=>{
  if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
  if(req.method!=="POST")return respond({error:"Method not allowed."},405);
  const url=Deno.env.get("SUPABASE_URL"),anon=Deno.env.get("SUPABASE_ANON_KEY"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if(!url||!anon||!service)return respond({error:"Server configuration is incomplete."},500);
  const authHeader=req.headers.get("Authorization")||"";if(!authHeader.startsWith("Bearer "))return respond({error:"Authentication required."},401);
  const caller=createClient(url,anon,{global:{headers:{Authorization:authHeader}}});
  const admin=createClient(url,service,{auth:{autoRefreshToken:false,persistSession:false}});
  const {data:auth,error:authError}=await caller.auth.getUser();if(authError||!auth.user)return respond({error:"Invalid session."},401);
  let body:{school_id?:string;teacher_id?:string;email?:string};try{body=await req.json()}catch{return respond({error:"Invalid JSON."},400)}
  const {school_id,teacher_id,email}=body;if(!school_id||!teacher_id||!email||!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email))return respond({error:"school_id, teacher_id and a valid email are required."},400);
  const {data:membership}=await caller.from("school_memberships").select("role,status").eq("school_id",school_id).eq("user_id",auth.user.id).eq("status","active").maybeSingle();
  if(!membership||!["owner","school_admin","head_teacher"].includes(membership.role))return respond({error:"Only school administrators can invite teachers."},403);
  const {data:teacher,error:teacherError}=await caller.from("teachers").select("id,email,user_id").eq("id",teacher_id).eq("school_id",school_id).maybeSingle();
  if(teacherError||!teacher)return respond({error:"Teacher record not found."},404);
  if(teacher.user_id)return respond({error:"This teacher already has a linked account."},409);
  if(teacher.email&&teacher.email.toLowerCase()!==email.toLowerCase())return respond({error:"Invitation email must match the teacher record."},400);
  const {data:existingUsers,error:listError}=await admin.auth.admin.listUsers({page:1,perPage:1000});
  if(listError)return respond({error:"Could not verify teacher account."},500);
  let teacherUser=existingUsers.users.find((u)=>u.email?.toLowerCase()===email.toLowerCase());
  if(!teacherUser){const {data:invited,error:inviteError}=await admin.auth.admin.inviteUserByEmail(email);if(inviteError||!invited.user)return respond({error:inviteError?.message||"Invitation failed."},400);teacherUser=invited.user;}
  const {error:updateError}=await admin.from("teachers").update({user_id:teacherUser.id,email}).eq("id",teacher_id).eq("school_id",school_id);
  if(updateError)return respond({error:"Account invited but teacher link could not be saved."},500);
  const {error:memberError}=await admin.from("school_memberships").upsert({school_id,user_id:teacherUser.id,role:"teacher",status:"active"},{onConflict:"school_id,user_id"});
  if(memberError)return respond({error:"Teacher account created but membership linking failed."},500);
  return respond({success:true,message:"Teacher invitation sent and school access linked."});
});
