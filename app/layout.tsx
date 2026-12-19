import type {Metadata} from 'next';
import './globals.css';
export const metadata:Metadata={title:{default:"RE:CONNECT — Kết nối nhu cầu. Tiếp nối vòng đời.",template:"%s | RE:CONNECT"},description:"Nền tảng mượn, chia sẻ và chuyển giao phụ kiện điện tử cho sinh viên VKU. Kiểm tra chất lượng, theo dõi giao dịch và tiếp nối vòng đời tài nguyên.",icons:{icon:"/brand/avatar.webp"},openGraph:{title:"RE:CONNECT — Kết nối tài nguyên sinh viên",description:"Kết nối nhu cầu. Tiếp nối vòng đời.",images:["/brand/avatar.webp"]}};
export default function RootLayout({children}:{children:React.ReactNode}){return <html lang="vi"><body>{children}</body></html>}
