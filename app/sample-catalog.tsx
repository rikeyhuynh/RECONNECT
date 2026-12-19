'use client';
import {useMemo,useState} from 'react';
import Link from 'next/link';
import {ArrowUpRight,Search,Inbox,Image as ImageIcon} from 'lucide-react';
import {categories} from './lib';

type SampleRoute='shared'|'direct';
type SampleState='ready'|'borrowed'|'pending_qc';
type SampleAsset={code:string;route:SampleRoute;category:string;name:string;specs:string;condition:string;state:SampleState;image:string};

// This reference catalog is illustrative only. It is not loaded into the real
// inventory, and these codes are never valid input for transactional RPCs.
export const sampleAssets:SampleAsset[]=[
 {code:'MAU-SA-01',route:'shared',category:'HDMI',name:'Cáp HDMI 2.0',specs:'HDMI Type A đực–đực · 1,5 m · minh họa hỗ trợ 4K/60 Hz',condition:'Ví dụ: vỏ cáp nguyên vẹn, hai đầu kết nối chắc chắn.',state:'ready',image:'01-hdmi.webp'},
 {code:'MAU-SA-02',route:'shared',category:'VGA',name:'Cáp VGA 15 chân',specs:'VGA DE-15 đực–đực · 1,5 m · truyền hình ảnh analog',condition:'Ví dụ: đầu cắm và ốc siết đầy đủ.',state:'ready',image:'02-vga.webp'},
 {code:'MAU-SA-03',route:'shared',category:'LAN',name:'Cáp mạng LAN Cat 6',specs:'RJ45 đực–đực · 3 m · Cat 6',condition:'Ví dụ: dây không gập gãy, lẫy RJ45 còn nguyên.',state:'ready',image:'03-lan.webp'},
 {code:'MAU-SA-04',route:'shared',category:'USB',name:'Cáp USB-A sang USB-C',specs:'USB-A đực → USB-C đực · 1 m · truyền dữ liệu USB 2.0',condition:'Ví dụ: phụ kiện đang được mượn luân phiên.',state:'borrowed',image:'04-usb-c.webp'},
 {code:'MAU-SA-05',route:'shared',category:'Đầu chuyển thụ động',name:'Đầu chuyển HDMI – DVI-D',specs:'HDMI Type A cái ↔ DVI-D đực · chỉ truyền hình ảnh số',condition:'Ví dụ: cần kiểm tra tương thích và độ chắc của cổng.',state:'pending_qc',image:'05-adapter.webp'},
 {code:'MAU-DM-01',route:'direct',category:'Đầu đọc thẻ',name:'Đầu đọc thẻ SD/microSD',specs:'USB-A · khe SD và microSD · đọc dữ liệu',condition:'Ví dụ: vỏ còn tốt, khe cắm sạch.',state:'ready',image:'06-card-reader.webp'},
 {code:'MAU-DM-02',route:'direct',category:'Chuột có dây',name:'Chuột quang USB màu đen',specs:'USB-A · 3 nút và con lăn · có dây',condition:'Ví dụ: nút bấm và con lăn hoạt động, dây nguyên vẹn.',state:'ready',image:'07-mouse-black.webp'},
 {code:'MAU-DM-03',route:'direct',category:'Bàn phím có dây',name:'Bàn phím USB có dây',specs:'USB-A · bố cục QWERTY · có cụm phím số',condition:'Ví dụ: phím đầy đủ, hoạt động ổn định.',state:'ready',image:'08-keyboard.webp'},
 {code:'MAU-DM-04',route:'direct',category:'Chuột có dây',name:'Chuột quang USB màu xám',specs:'USB-A · 3 nút và con lăn · có dây',condition:'Ví dụ: có dấu sử dụng nhẹ, cần kiểm tra nút và cảm biến.',state:'pending_qc',image:'09-mouse-gray.webp'},
 {code:'MAU-DM-05',route:'direct',category:'USB',name:'Cáp Micro USB',specs:'USB-A đực → Micro USB-B đực · 0,5 m · USB 2.0',condition:'Ví dụ: dây còn sử dụng được, đầu cắm không cong vênh.',state:'ready',image:'10-micro-usb.webp'},
 {code:'MAU-DM-06',route:'direct',category:'Đầu chuyển thụ động',name:'Đầu chuyển USB-A – USB-C',specs:'USB-A đực → USB-C cái · chuyển đổi kết nối dữ liệu',condition:'Ví dụ: đầu chuyển gọn, cần thử trên thiết bị phù hợp.',state:'ready',image:'11-usb-adapter.webp'},
 {code:'MAU-SA-06',route:'shared',category:'HDMI',name:'Cáp HDMI bọc dù',specs:'HDMI Type A đực–đực · 3 m · minh họa chuẩn HDMI 1.4',condition:'Ví dụ: lớp bọc nguyên vẹn, cổng không lỏng.',state:'ready',image:'12-hdmi-braided.webp'},
];
const statusText:Record<SampleState,string>={ready:'Sẵn sàng (mẫu)',borrowed:'Đang mượn (mẫu)',pending_qc:'Chờ QC (mẫu)'};
const routeText:Record<SampleRoute,string>={shared:'Shared Access',direct:'Direct Match'};
function SampleGrid({rows}:{rows:SampleAsset[]}){
 return rows.length?<div className="asset-grid">{rows.map(a=><article key={a.code} className="asset-card sample-card">
   <div className="asset-image sample-image"><img src={'/samples/'+a.image} alt={'Ảnh minh họa '+a.name} loading="lazy"/><span className="sample-image-label">ẢNH MINH HỌA</span><span className={'badge '+a.state}><span/>{statusText[a.state]}</span></div>
   <div className="asset-body"><span className="muted tiny">{a.code} · {routeText[a.route]}</span><h3>{a.name}</h3><p>{a.specs}</p><p className="muted">{a.condition}</p><div className="sample-nontransaction">Không nhận yêu cầu từ dữ liệu mẫu</div></div>
  </article>)}</div>:<div className="empty"><Inbox size={34}/><h3>Không có món mẫu phù hợp</h3><p>Thử thay đổi bộ lọc để xem các phụ kiện khác.</p></div>;
}

export function SampleRouteShelf({route,query='',category=''}:{route:SampleRoute;query?:string;category?:string}){
 const normalized=query.trim().toLocaleLowerCase('vi');
 const rows=sampleAssets.filter(a=>a.route===route&&(!category||a.category===category)&&(!normalized||[a.name,a.specs,a.code,a.category].join(' ').toLocaleLowerCase('vi').includes(normalized)));
 return <section className="sample-shelf" aria-label={'Kho minh họa '+routeText[route]}>
  <div className="list-heading"><h2>Danh mục minh họa</h2><span>{rows.length} món mẫu</span></div>
  <div className="sample-notice"><ImageIcon size={23}/><div><strong>Phụ kiện minh họa — không phải hàng có sẵn.</strong><p>Ảnh và trạng thái dùng để trải nghiệm danh mục. Không thể gửi yêu cầu mượn hoặc ghép chuyển giao từ các món mẫu.</p></div></div>
  <SampleGrid rows={rows}/>
 </section>
}
export default function SampleCatalog(){
 const [route,setRoute]=useState<''|SampleRoute>(''),[category,setCategory]=useState(''),[query,setQuery]=useState(''),[status,setStatus]=useState<''|SampleState>('');
 const result=useMemo(()=>sampleAssets.filter(a=>(!route||a.route===route)&&(!category||a.category===category)&&(!status||a.state===status)&&(!query.trim()||[a.name,a.specs,a.code,a.category].join(' ').toLocaleLowerCase('vi').includes(query.trim().toLocaleLowerCase('vi')))),[route,category,query,status]);
 return <>
 <section className="page-head"><div className="wrap page-head-inner"><div><span className="eyebrow"><span/> DANH MỤC MINH HỌA</span><h1>Khám phá kho mẫu.</h1><p>Làm quen với danh mục phụ kiện, thông số tương thích và cách phân loại của RE:CONNECT.</p></div><Link className="btn outline" href="/shared">Đến kho thực tế <ArrowUpRight size={17}/></Link></div></section>
 <section className="wrap section compact">
  <div className="sample-notice"><ImageIcon size={23}/><div><strong>Đây là dữ liệu minh họa, không phải kho phụ kiện thực tế.</strong><p>Ảnh và trạng thái được tạo để trải nghiệm giao diện. Không có món nào trong danh mục này được đặt mượn, ghép chuyển giao hoặc tính vào chỉ số tác động.</p></div></div>
  <div className="sample-route-tabs" role="group" aria-label="Chọn tuyến minh họa">
    {([{value:'',label:'Tất cả',count:sampleAssets.length},{value:'shared',label:'Shared Access',count:sampleAssets.filter(a=>a.route==='shared').length},{value:'direct',label:'Direct Match',count:sampleAssets.filter(a=>a.route==='direct').length}] as const).map(t=><button className={route===t.value?'active':''} key={t.value} aria-pressed={route===t.value} onClick={()=>{setRoute(t.value);setCategory('');setStatus('')}}>{t.label}<span>{t.count}</span></button>)}
  </div>
  <div className="filter-panel"><div className="sample-filter-row">
    <label className="field search-field"><span>Tìm kiếm mẫu</span><div><Search size={19}/><input value={query} onChange={e=>setQuery(e.target.value)} placeholder="HDMI, USB, mã mẫu..."/></div></label>
    <label className="field"><span>Loại phụ kiện</span><select value={category} onChange={e=>setCategory(e.target.value)}><option value="">Tất cả</option>{categories.map(c=><option key={c}>{c}</option>)}</select></label>
    <label className="field"><span>Trạng thái minh họa</span><select value={status} onChange={e=>setStatus(e.target.value as SampleState|'')}><option value="">Tất cả</option>{Object.entries(statusText).map(([value,label])=><option value={value} key={value}>{label}</option>)}</select></label>
  </div><div className="filter-bottom"><span className="muted tiny">Chỉ xem · không tạo giao dịch</span><button type="button" className="text-btn" onClick={()=>{setQuery('');setCategory('');setStatus('');setRoute('')}}>Xóa bộ lọc</button></div></div>
  <div className="list-heading"><h2>Phụ kiện minh họa</h2><span>{result.length} kết quả</span></div>
  <SampleGrid rows={result}/>
  <div className="section-end sample-actions"><Link className="btn" href="/shared">Kho mượn thực tế <ArrowUpRight size={17}/></Link><Link className="btn outline" href="/direct">Nhu cầu chuyển giao thực tế <ArrowUpRight size={17}/></Link></div>
 </section>
 </>;
}
