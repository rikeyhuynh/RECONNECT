'use client';

import {useEffect,useMemo,useState} from 'react';
import Link from 'next/link';
import {ArrowLeft,ArrowUpRight,Download,Printer,QrCode,Search,ShieldCheck,Plug,LoaderCircle} from 'lucide-react';
import {supabase,photo,states,errorText,type Row} from './lib';
import {sampleAssets} from './sample-catalog';

const SITE_URL='https://reconnect-ecru.vercel.app';
const routeName=(r:string)=>r==='shared'?'Shared Access':'Direct Match';
export const validAssetCode=(code:string)=>/^RC-[0-9]{5,}$/.test(code)||/^MAU-(SA|DM)-[0-9]{2}$/.test(code);
export const assetHref=(code:string)=>'/asset/'+encodeURIComponent(code);
export const labelHref=(code:string)=>'/labels/'+encodeURIComponent(code);
export const assetUrl=(code:string)=>SITE_URL+assetHref(code);
const demoLabel=sampleAssets[0];

/** The printed QR contains only the permanent asset URL — no token, PII or transaction data. */
export function QrLabels({assets,selection}:{assets:Row[];selection?:string}){
 const [query,setQuery]=useState(''),[route,setRoute]=useState(''),[images,setImages]=useState<Record<string,string>>({}),[error,setError]=useState('');
 const all=useMemo(()=>assets.map(a=>({code:String(a.code),name:String(a.name),route:String(a.route),sample:false})).sort((a,b)=>a.code.localeCompare(b.code)),[assets]);
 const sample=selection===demoLabel.code||(!selection&&!all.length);
 const rows=useMemo(()=>sample?[{code:demoLabel.code,name:demoLabel.name,route:demoLabel.route,sample:true}]:all.filter(a=>(!selection||selection===a.code)&&(!route||route===a.route)&&(!query||[a.code,a.name].join(' ').toLocaleLowerCase('vi').includes(query.trim().toLocaleLowerCase('vi')))),[all,query,route,selection,sample]);
 const codes=rows.map(a=>a.code).join('|');
 useEffect(()=>{
  let alive=true;
  setError('');
  if(!codes){setImages({});return}
  (async()=>{
   const {default:QRCode}=await import('qrcode');
   const pairs=await Promise.all(codes.split('|').map(async code=>[code,await QRCode.toDataURL(assetUrl(code),{width:640,margin:4,errorCorrectionLevel:'M',color:{dark:'#000000',light:'#ffffff'}})] as const));
   if(alive)setImages(Object.fromEntries(pairs));
  })().catch(e=>{if(alive)setError(errorText(e))});
  return()=>{alive=false};
 },[codes]);
 const ready=rows.length>0&&rows.every(r=>Boolean(images[r.code]));
 return <>
 <section className="page-head qr-screen"><div className="wrap page-head-inner"><div><span className="eyebrow"><span/> QUẢN TRỊ KHO</span><h1>Tem định danh QR.</h1><p>Mỗi phụ kiện có một mã định danh cố định. Quét QR bằng camera điện thoại để xem hồ sơ và trạng thái hiện tại.</p></div><Link href="/admin" className="btn outline"><ArrowLeft size={18}/> Quay lại quản trị</Link></div></section>
 <section className="wrap section compact qr-label-page">
  <div className="qr-screen qr-controls">
   {sample?<div className="sample-notice"><QrCode size={23}/><div><strong>Tem mẫu để thử quét QR — không gắn lên phụ kiện thật.</strong><p>Kho thực tế chưa có món hoặc bạn đang xem tem thử. Khi thêm phụ kiện, hệ thống tự tạo tem từ mã RC của món đó.</p></div></div>:<div className="info-panel"><div><h3>In tem cho phụ kiện thật</h3><p>Chọn món hoặc lọc danh mục. In đúng khổ, giữ nền trắng và khoảng trống quanh QR.</p></div><Link className="btn outline" href="/labels/MAU-SA-01">Xem tem mẫu <ArrowUpRight size={16}/></Link></div>}
   {!selection&&!sample&&<div className="filter-panel"><div className="sample-filter-row qr-filter-row"><label className="field search-field"><span>Tìm mã hoặc tên phụ kiện</span><div><Search size={18}/><input value={query} onChange={e=>setQuery(e.target.value)} placeholder="RC-00001…"/></div></label><label className="field"><span>Tuyến</span><select value={route} onChange={e=>setRoute(e.target.value)}><option value="">Tất cả</option><option value="shared">Shared Access</option><option value="direct">Direct Match</option></select></label></div></div>}
   <div className="list-heading"><h2>{sample?'Tem thử nghiệm':selection?'Tem phụ kiện':'Danh sách tem'}</h2><div className="actions">{selection&&<Link className="btn outline" href="/labels">Tất cả tem <ArrowUpRight size={16}/></Link>}<button className="btn" disabled={!ready} onClick={()=>window.print()}><Printer size={18}/> In {rows.length||''} tem / Lưu PDF</button></div></div>
   {error&&<div className="warning" role="alert">Không tạo được QR: {error}. Vui lòng tải lại.</div>}
  </div>
  {!rows.length?<div className="empty"><QrCode size={30}/><h3>Không tìm thấy phụ kiện</h3><p>Kiểm tra lại mã định danh hoặc bộ lọc.</p><Link className="btn outline" href="/labels">Xem tất cả tem</Link></div>:<div className="qr-print-area">
   {rows.map(a=><div className="qr-label-wrap" key={a.code}>
    <article className={'qr-label '+(a.sample?'qr-label-demo':'')}>
      <div className="qr-mark">{images[a.code]?<img src={images[a.code]} alt={'Mã QR '+a.code}/>:<LoaderCircle size={32}/>}</div>
      <div className="qr-label-text"><span className="qr-wordmark">RE<span>:</span>CONNECT</span><strong>{a.code}</strong><span className="qr-label-name">{a.name}</span><small>{a.sample?'TEM MẪU · KHÔNG GẮN MÓN THẬT':routeName(a.route)}</small><span className="qr-label-hint">Quét QR xem hồ sơ</span></div>
    </article>
    <div className="qr-screen qr-label-actions"><Link className="text-btn" href={assetHref(a.code)}>Mở hồ sơ <ArrowUpRight size={15}/></Link>{images[a.code]&&<a className="text-btn" href={images[a.code]} download={'RECONNECT-'+a.code+'.png'}><Download size={15}/> Tải PNG</a>}</div>
   </div>)}
  </div>}
  <p className="qr-screen muted tiny">Mỗi tem chỉ chứa đường dẫn hồ sơ phụ kiện, không chứa email, số điện thoại, mã sinh viên hay lịch giao nhận riêng.</p>
 </section></>
}

type AssetProps={code:string;authReady:boolean;uid?:string;isAdmin:boolean;refreshAssetRows:Row[]|undefined;onLoan:(asset:Row)=>void;onDirect:(asset:Row)=>void;onLogin:()=>void};
export function AssetProfile({code,authReady,uid,isAdmin,refreshAssetRows,onLoan,onDirect,onLogin}:AssetProps){
 const demo=sampleAssets.find(a=>a.code===code);
 const key=authReady+':'+(uid||'guest')+':'+code;
 const [result,setResult]=useState<{key:string;asset:Row|null;error?:string}>({key:'',asset:null});
 useEffect(()=>{
  if(demo||!authReady)return;
  let alive=true;
  if(!validAssetCode(code)||!supabase){setResult({key,asset:null});return}
  void supabase.from('assets').select('id,code,name,category,specs,condition_notes,route,state,published,image_path').eq('code',code).maybeSingle().then(({data,error})=>{
   if(alive)setResult({key,asset:data,error:error?errorText(error):undefined});
  });
  return()=>{alive=false};
 },[code,key,demo,authReady,refreshAssetRows]);
 const pending=!demo&&(!authReady||result.key!==key);
 const a:Row|null=demo?{...demo,condition_notes:demo.condition}:result.asset;
 if(pending)return <div className="loading"><LoaderCircle/> Đang xác minh hồ sơ phụ kiện…</div>;
 if(!a||(!demo&&result.error))return <section className="wrap section"><div className="empty"><ShieldCheck size={36}/><h2>{result.error?'Không tải được hồ sơ':'Phụ kiện chưa được công khai hoặc không tồn tại'}</h2><p>{result.error||'Hãy kiểm tra lại mã trên tem. Nhân sự hoặc người đang có giao dịch cần đăng nhập để xem hồ sơ được phép truy cập.'}</p><div className="actions">{!uid&&<button className="btn" onClick={onLogin}>Đăng nhập</button>}<Link href="/shared" className="btn outline">Về danh mục</Link>{isAdmin&&<Link href="/admin" className="btn outline">Về quản trị</Link>}</div></div></section>;
 const ready=!demo&&a.published&&a.state==='ready';
 const src=demo?'/samples/'+demo.image:photo(a.image_path);
 return <>
 <section className="page-head"><div className="wrap page-head-inner"><div><span className="eyebrow"><span/> {demo?'HỒ SƠ MINH HỌA':'HỒ SƠ PHỤ KIỆN'} · {routeName(a.route)}</span><h1>{a.name}</h1><p>Mã định danh {a.code}</p></div><Link href={a.route==='shared'?'/shared':'/direct'} className="btn outline"><ArrowLeft size={17}/> Về danh mục</Link></div></section>
 <section className="wrap section compact">
 {demo&&<div className="sample-notice"><QrCode size={23}/><div><strong>Đây là hồ sơ thử nghiệm QR.</strong><p>Ảnh và thông tin chỉ minh họa; không thể giao dịch thật.</p></div></div>}
 <article className="panel qr-asset-profile">
  <div className="asset-image">{src?<img alt={demo?'Ảnh minh họa '+a.name:a.name} src={src}/>:<div className="asset-placeholder"><Plug size={42}/><span>Chưa có ảnh</span></div>}</div>
  <div className="qr-profile-content"><div className="list-heading"><h2>Thông tin phụ kiện</h2><span className={'badge '+a.state}><span/>{states[a.state]||a.state}{demo?' (mẫu)':''}</span></div>
  <dl className="qr-profile-dl"><dt>Mã định danh</dt><dd>{a.code}</dd><dt>Tuyến lưu thông</dt><dd>{routeName(a.route)}</dd><dt>Loại phụ kiện</dt><dd>{a.category}</dd><dt>Chuẩn tương thích</dt><dd>{a.specs}</dd><dt>Tình trạng</dt><dd>{a.condition_notes||'Thông tin đang được cập nhật.'}</dd></dl>
  {!demo&&isAdmin&&<p className="muted tiny">{a.published?'Hồ sơ đã công khai.':'Hồ sơ hiện chưa công khai cho người dùng.'}</p>}
  <div className="actions">{ready&&a.route==='shared'&&<button className="btn" onClick={()=>onLoan(a)}>Yêu cầu mượn <ArrowUpRight size={16}/></button>}{ready&&a.route==='direct'&&<button className="btn" onClick={()=>onDirect(a)}>Gửi nhu cầu tương thích <ArrowUpRight size={16}/></button>}{isAdmin&&!demo&&<Link className="btn outline" href={labelHref(a.code)}><QrCode size={17}/> In / tải mã QR</Link>}{demo&&<Link href="/sample" className="btn outline">Xem kho mẫu <ArrowUpRight size={16}/></Link>}</div>
  {!demo&&!ready&&<p className="muted tiny">Phụ kiện hiện không đủ điều kiện nhận yêu cầu mới. Vui lòng xem danh mục hoặc liên hệ đội vận hành.</p>}
  </div>
 </article></section></>
}
