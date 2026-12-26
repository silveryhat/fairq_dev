// Nail Salon FairQ — Bilingual i18n + Interactive Live Queue & 2.5D Isometric Floor Demo

const I18N = {
  en: {
    'nav.skip': 'Skip to interactive demo',
    'nav.demo': 'Live Demo',
    'nav.how': 'How It Works',
    'nav.menu': 'Menu',
    'nav.gallery': 'Gallery',
    'nav.download': 'App Store',
    'hero.title': 'Fair turns for busy nail salons.',
    'hero.lead': 'A calm front-desk kiosk that pairs an interactive 2.5D salon floor with exact 1:10 turn-point rotation—built for shared iPads and phones, offline-first, and bilingual in English and Vietnamese.',
    'hero.cta.appstore': 'Free on the App Store',
    'hero.cta.demo': 'Try Live Demo',
    'hero.platform': 'For iPad & iPhone (iOS 15+) · Works 100% offline · Android coming soon',
    'hero.fact1.val': '$10 = 1.0 pt',
    'hero.fact1.label': 'Exact 0.1-pt ledger, zero guesswork',
    'hero.fact2.val': 'EN · VI',
    'hero.fact2.label': 'Instant live language toggle',
    'hero.fact3.val': 'Up to 25',
    'hero.fact3.label': 'Stations scale automatically',
    'hero.stage.loading': 'Loading 3D salon studio…',
    'hero.stage.wall': 'Wall Slats',
    'hero.stage.hint': 'Drag to orbit',
    'demo.title': 'Try the real FairQ front desk right here',
    'demo.subtitle': 'Assign walk-ins or appointments, split transfers by dollar amount, tap idle technicians to say hi, feed the koi fish, toggle the wall sconces, or customize the salon decor—no download required.',
    'demo.custom.tile': 'Floor Tile',
    'demo.custom.slats': 'Wall Slats',
    'demo.custom.fountain': 'Water Fountain',
    'demo.custom.altar': 'Ông Địa Altar',
    'demo.salon_name': 'Lotus Nail & Spa',
    'demo.reset': 'Reset',
    'demo.mode.live': 'Live',
    'demo.mode.static': 'Static',
    'demo.floor.hint': 'Tap technicians, wall lights, or the koi tank',
    'demo.btn.assign': 'Assign',
    'demo.btn.clockin': 'Clock In',
    'demo.up_next': 'UP NEXT',
    'demo.group.available': 'Available',
    'demo.group.busy': 'Busy',
    'demo.group.break': 'On Break',
    'demo.action.break': 'Break',
    'demo.action.return': 'Return',
    'demo.action.finish': 'Finish',
    'demo.action.transfer': 'Transfer',
    'demo.status.on_break': 'On Break',
    'demo.unit.pts': 'pts',
    'tile.oak_plank': 'Warm Oak',
    'tile.cream_marble': 'Cream Marble',
    'tile.blush_checker': 'Blush & Cream Checker',
    'tile.slate_porcelain': 'Slate Porcelain',
    'tile.sage_ceramic': 'Sage Ceramic',
    'tile.travertine_sand': 'Travertine Sand',
    'slat.warm_oak': 'Warm Oak',
    'slat.space_gray': 'Space Gray',
    'slat.sage_green': 'Sage Green',
    'slat.warm_beige': 'Warm Beige',
    'fountain.zen_bamboo': 'Zen Stone & Bamboo',
    'fountain.lotus_ceramic': 'Cream Ceramic Lotus',
    'fountain.terracotta_urn': 'Terracotta Spa Urn',
    'altar.honey_oak': 'Warm Honey Oak',
    'altar.rosewood': 'Classic Rosewood',
    'altar.cream_walnut': 'Cream & Walnut',
    'common.hidden': 'Hidden',
    'common.cancel': 'Cancel',
    'common.confirm': 'Confirm',
    'math.title': 'Every turn is transparent down to 0.1 point',
    'math.body': 'No hidden algorithms or front-desk favoritism. Every service converts cleanly at $10 = 1.0 pt, sorts available technicians by lowest daily points (breaking ties by earliest idle timestamp), and records every appointment reduction, late grace, and split transfer in a readable shift log.',
    'math.item1.title': 'Walk-Ins & Appointments',
    'math.item1.desc': 'Apply configurable appointment point reductions automatically, or adjust a single service’s points on the fly with clear preview copy.',
    'math.item2.title': 'Clean Dollar Split Transfers',
    'math.item2.desc': 'Hand off a manicure or pedicure mid-service with a live dollar slider so both technicians get exact credit.',
    'math.item3.title': 'Optional Late-Arrival Rule',
    'math.item3.desc': 'Automatically applies a fair catch-up penalty when a technician clocks in past your salon’s grace window.',
    'math.plate.title': 'Fair Turn Ledger Example',
    'math.plate.row1': 'Idle since 9:00 AM · 0 turns',
    'math.plate.row2': 'Classic Manicure ($25) · Walk-In',
    'math.plate.row3': 'Deluxe Pedicure ($55) · Split $20/$35',
    'math.plate.foot': 'Illustrative shift example · Automatically resets cleanly at local midnight',
    'salon.title': 'Designed for the way nail salons actually run',
    'salon.body': 'From bilingual front desks to patchy salon Wi-Fi, FairQ stays fast, private, and calm all day—without forcing cloud accounts or monthly per-seat fees.',
    'salon.item1.title': 'True English & Tiếng Việt Parity',
    'salon.item1.desc': 'Switch the entire kiosk, event log, and exported shift PDF reports between English and Vietnamese in one tap.',
    'salon.item2.title': 'Offline-First with Encrypted Backups',
    'salon.item2.desc': 'All queue and shift data stay locally in SQLite on your device. Export AES-256 encrypted .fairqbackup archives anytime.',
    'salon.item3.title': 'Owner Hub & Technician Portal',
    'salon.item3.desc': 'PIN-protected owner settings, custom service menus, PDF shift summaries, and a self-service tech portal for avatars & 30/60/90-day turn records.',
    'salon.plate.p1': '12 Hand-Crafted 3D-Rendered Tech Avatars',
    'salon.plate.p1m': '6 female + 6 male presets with uniform mode',
    'salon.plate.p2': 'Personalize Your Salon Atmosphere',
    'salon.plate.p2m': '6 floor tiles · 4 wall slats · 3 Ông Địa altars · 7 animated water fountains',
    'salon.plate.p3': 'Zero-Lag Static & Live Modes',
    'salon.plate.p3m': 'Toggle 24fps ambient animations or 0fps battery-saving Static mode anytime',
    'showcase.title': 'Make the salon floor feel like yours',
    'showcase.subtitle': 'Mix and match 6 floor tiles, 4 wall slat finishes, 3 Ông Địa altars, 7 animated corner water fountains, and up to 12 custom-styled technicians.',
    'showcase.techs': '{n} Technicians',
    'showcase.slide1.title': 'Classic Warm Oak & Space Gray',
    'showcase.slide2.title': 'Cream Marble & Sage Botanical',
    'showcase.slide3.title': 'Blush Checker & Warm Beige',
    'showcase.slide4.title': 'Slate Porcelain & Warm Oak',
    'showcase.slide5.title': 'Travertine Sand & Ceramic Lotus',
    'cta.title': 'Bring calm, fair turns to your front desk',
    'cta.subtitle': 'Start with your whole team in under two minutes—bilingual in English and Vietnamese, 100% offline-ready, and free for up to 5 technicians.',
    'faq.title': 'Common questions from salon owners',
    'faq.subtitle': 'Simple, honest answers—no tech jargon required.',
    'faq.q1': 'What does FairQ actually do for my salon?',
    'faq.a1': 'It replaces your paper turn list or whiteboard. Whenever a client walks in, FairQ shows you who is next so every technician gets a fair turn without arguing.',
    'faq.q2': 'How does it decide who goes next?',
    'faq.a2': 'Every $10 of work equals 1.0 point. Whoever has the fewest points goes next. If two people have the same points, the one who has been waiting longer goes first.',
    'faq.q3': 'Do I need Wi-Fi or the internet for it to work?',
    'faq.a3': "No! FairQ works 100% offline. Even if your salon's Wi-Fi goes down on a busy Saturday, your turn list keeps working normally.",
    'faq.q4': 'Can my team use it in Vietnamese and English?',
    'faq.a4': 'Yes. Tap the language button at the top and everything—buttons, service names, and reports—switches between English and Vietnamese right away.',
    'faq.q5': 'What if a technician hands off a client halfway through?',
    'faq.a5': 'Tap Transfer, pick the second technician, and slide the dollar bar to split the price. Both technicians get the exact right points.',
    'faq.q6': 'What happens to appointments or technicians who arrive late?',
    'faq.a6': 'You can turn on automatic point rules for appointments and late arrivals in Owner Settings. Once you set them, FairQ does the math for you every time.',
    'faq.q7': 'Do my technicians need to download anything on their own phones?',
    'faq.a7': "No. You only need one iPad or iPhone at your front desk. Everyone's turns, breaks, and points are managed right there.",
    'faq.q8': 'Can technicians change their own points or settings?',
    'faq.a8': 'No. Your Owner Hub is locked with a secret 6-digit PIN that only you know, so no one can change the rules or erase turns.',
    'faq.q9': 'What happens at the end of the night? Do I have to erase everything?',
    'faq.a9': "No! You can save or print a PDF summary of the day, and FairQ automatically resets everyone's points to zero at midnight for a fresh start tomorrow.",
    'faq.q10': 'How much does it cost to try?',
    'faq.a10': 'It is free to start with up to 5 technicians—no credit card needed. You only upgrade if you have a bigger team.',
    'flip.to_avatars': 'Click to flip →',
    'flip.to_ledger': '← Click to flip back',
    'footer.tagline': 'Calm, fair turn rotation for modern nail salons—built for shared front-desk iPads and iPhones.',
    'footer.badge': 'iOS 15+ · No Cloud Account Required',
    'footer.trust1.title': '100% Offline-First',
    'footer.trust1.desc': 'On-device SQLite—works even when salon Wi-Fi drops',
    'footer.trust2.title': 'AES-256 Encrypted Backups',
    'footer.trust2.desc': 'PIN-locked Owner Hub & Keychain-secured credentials',
    'footer.trust3.title': 'True EN & Tiếng Việt Parity',
    'footer.trust3.desc': 'Every button, shift log & PDF report in both languages',
    'footer.col1.title': 'Built for Fairness',
    'footer.col1.i1': '$10 = 1.0 pt transparent ledger',
    'footer.col1.i2': 'Live dollar-split transfers',
    'footer.col1.i3': 'Clean midnight auto-reset',
    'footer.col1.i4': 'Exportable shift PDF summaries',
    'footer.col2.title': 'Resources',
    'footer.faq_link': 'Owner FAQ',
    'footer.privacy': 'Privacy',
    'footer.copy': 'iOS 15+ (iPad & iPhone) · Android coming soon · Local-first & private',
    'common.close': 'Close',
    'privacy.title': 'Privacy Statement',
    'privacy.intro': 'Nail Salon FairQ is built to keep your salon’s daily operations private, fast, and under your complete control.',
    'privacy.h1': '100% Local-First Storage',
    'privacy.p1': 'All turn rotation logs, technician rosters, service menus, and shift summaries are stored locally on your iPad or iPhone in an on-device SQLite database.',
    'privacy.h2': 'No Cloud Accounts or Tracking',
    'privacy.p2': 'FairQ does not require cloud sign-ins, does not collect client personal information, and contains zero third-party analytics or advertising trackers.',
    'privacy.h3': 'AES-256 Encrypted Backups',
    'privacy.p3': 'When you export a .fairqbackup archive, it is encrypted directly on your device with AES-256 before you choose where to save or share it.',
    'privacy.h4': 'PIN-Protected Owner Controls',
    'privacy.p4': 'Your Owner Hub PIN and security credentials remain protected inside your device’s local Keychain.',
    // Dynamic demo strings
    'stat.served': 'Served: {n}',
    'stat.busy': 'Busy: {n}',
    'stat.idle': 'Idle: {n}',
    'stat.late': 'Late: {n}',
    'stat.upnext': 'UP NEXT: {name}',
    'stat.everyone_busy': 'Everyone is busy!',
    'modal.assign.walkin': 'Walk-In',
    'modal.assign.appt': 'Appointment',
    'modal.assign.to': 'Assign To',
    'modal.assign.services': 'Service Selection',
    'modal.assign.override_section': 'Manual pts Override',
    'modal.assign.override_toggle': 'Override Base pts',
    'modal.assign.override_preview': '{name} will now receive {final} pts instead of {base} pts',
    'modal.assign.appt_note': 'Appointment Reduction: -20% pts',
    'modal.transfer.title': 'Transfer',
    'modal.transfer.recipient': 'Recipient',
    'modal.transfer.split': 'Revenue Splitting',
    'modal.transfer.summary': '{source} keeps: ${kept} | {recipient} gets: ${transferred}',
    'modal.clockin.title': 'Clock In',
    'modal.clockin.all_in': 'All demo technicians are already clocked in.',
    'toast.fed': 'Dropped fish food ({left} left this hour)',
    'toast.full': 'Fish are full! Max 7 feedings/hour',
    'toast.appstore': 'Nail Salon FairQ for iOS is launching soon on the App Store.',
    'event.ready': 'Lotus Nail & Spa demo ready — tap Assign to start a turn.',
    'event.started': '{tech} started {service}',
    'event.finished': '{tech} finished {service} (+{pts} pts)',
    'event.transfer': '{source} transferred {service} to {target} (${kept}/${got})',
    'event.break': '{tech} stepped away on break',
    'event.return': '{tech} returned from break',
    'event.clockin': '{tech} clocked in',
  },
  vi: {
    'nav.skip': 'Đi tới bản dùng thử trực tiếp',
    'nav.demo': 'Dùng thử',
    'nav.how': 'Cách hoạt động',
    'nav.menu': 'Menu',
    'nav.gallery': 'Thư viện',
    'nav.download': 'App Store',
    'hero.title': 'Chia tua công bằng cho tiệm nail đông khách.',
    'hero.lead': 'Ứng dụng quầy lễ tân kết hợp sàn tiệm 2.5D sinh động với công thức chia điểm 1:10 minh bạch—thiết kế cho iPad và điện thoại dùng chung, chạy ngoại tuyến 100% và song ngữ Anh – Việt.',
    'hero.cta.appstore': 'Miễn phí trên App Store',
    'hero.cta.demo': 'Dùng thử ngay',
    'hero.platform': 'Cho iPad & iPhone (iOS 15+) · Chạy ngoại tuyến 100% · Sắp có Android',
    'hero.fact1.val': '$10 = 1.0 điểm',
    'hero.fact1.label': 'Tính chính xác từng 0.1 điểm',
    'hero.fact2.val': 'EN · VI',
    'hero.fact2.label': 'Chuyển ngôn ngữ tức thì',
    'hero.fact3.val': 'Tới 25 thợ',
    'hero.fact3.label': 'Tự động mở rộng sàn tiệm',
    'hero.stage.loading': 'Đang tải không gian 3D…',
    'hero.stage.wall': 'Nan gỗ tường',
    'hero.stage.hint': 'Kéo để xoay 3D',
    'demo.title': 'Trải nghiệm quầy chia tua FairQ trực tiếp tại đây',
    'demo.subtitle': 'Nhận khách vãng lai hoặc khách hẹn, chia doanh thu khi chuyển khách, chạm vào thợ đang rảnh, cho cá koi ăn, bật/tắt đèn tường hoặc đổi gạch lát sàn & đài phun nước—không cần tải app.',
    'demo.custom.tile': 'Gạch lát sàn',
    'demo.custom.slats': 'Nan gỗ tường',
    'demo.custom.fountain': 'Đài phun nước',
    'demo.custom.altar': 'Bàn thờ Ông Địa',
    'demo.salon_name': 'Lotus Nail & Spa',
    'demo.reset': 'Đặt lại',
    'demo.mode.live': 'Động',
    'demo.mode.static': 'Tĩnh',
    'demo.floor.hint': 'Chạm vào thợ, đèn tường hoặc hồ cá koi',
    'demo.btn.assign': 'Nhận khách',
    'demo.btn.clockin': 'Vào ca',
    'demo.up_next': 'TIẾP THEO',
    'demo.group.available': 'Sẵn sàng',
    'demo.group.busy': 'Đang làm',
    'demo.group.break': 'Đang nghỉ',
    'demo.action.break': 'Tạm nghỉ',
    'demo.action.return': 'Quay lại',
    'demo.action.finish': 'Hoàn tất',
    'demo.action.transfer': 'Chuyển',
    'demo.status.on_break': 'Đang nghỉ',
    'demo.unit.pts': 'điểm',
    'tile.oak_plank': 'Gỗ sồi ấm',
    'tile.cream_marble': 'Đá cẩm thạch kem',
    'tile.blush_checker': 'Caro kem hồng',
    'tile.slate_porcelain': 'Đá phiến xám',
    'tile.sage_ceramic': 'Gạch men xanh rêu',
    'tile.travertine_sand': 'Đá cát tự nhiên',
    'slat.warm_oak': 'Gỗ sồi ấm',
    'slat.space_gray': 'Xám khói',
    'slat.sage_green': 'Xanh rêu',
    'slat.warm_beige': 'Kem be',
    'fountain.zen_bamboo': 'Đá & Tre thiền',
    'fountain.lotus_ceramic': 'Hoa sen gốm kem',
    'fountain.terracotta_urn': 'Chum gốm đất nung',
    'altar.honey_oak': 'Gỗ sồi mật ong',
    'altar.rosewood': 'Gỗ hương cổ điển',
    'altar.cream_walnut': 'Kem & Óc chó',
    'common.hidden': 'Ẩn',
    'common.cancel': 'Hủy',
    'common.confirm': 'Xác nhận',
    'math.title': 'Mọi lượt tua đều minh bạch đến từng 0.1 điểm',
    'math.body': 'Không thiên vị, không tranh cãi ở quầy lễ tân. Mỗi dịch vụ quy đổi rõ ràng $10 = 1.0 điểm, tự động xếp người ít điểm nhất lên trước và ghi đầy đủ giảm điểm khách hẹn, quy tắc đi trễ và chia tua trong nhật ký ca.',
    'math.item1.title': 'Khách vãng lai & Khách hẹn',
    'math.item1.desc': 'Tự động áp dụng phần trăm giảm điểm cho khách hẹn, hoặc điều chỉnh cộng/trừ điểm cho dịch vụ ngay tại quầy.',
    'math.item2.title': 'Chuyển khách & Chia tiền trực quan',
    'math.item2.desc': 'Chuyển khách giữa chừng với thanh trượt chia tiền theo đô la để cả hai thợ đều nhận điểm chính xác.',
    'math.item3.title': 'Quy tắc đi trễ tùy chọn',
    'math.item3.desc': 'Tự động tính điểm bù công bằng khi thợ vào ca trễ quá thời gian ân hạn của tiệm.',
    'math.plate.title': 'Ví dụ bảng điểm chia tua',
    'math.plate.row1': 'Rảnh từ 9:00 sáng · 0 tua',
    'math.plate.row2': 'Classic Manicure ($25) · Vãng lai',
    'math.plate.row3': 'Deluxe Pedicure ($55) · Chia $20/$35',
    'math.plate.foot': 'Ví dụ minh họa · Tự động đặt lại sạch sẽ vào nửa đêm theo giờ tiệm',
    'salon.title': 'Thiết kế đúng với nhịp vận hành thực tế của tiệm nail',
    'salon.body': 'Từ quầy lễ tân song ngữ đến Wi-Fi tiệm chập chờn, FairQ luôn mượt mà, riêng tư và êm dịu suốt cả ngày—không cần tài khoản đám mây bắt buộc hay tính phí theo đầu thợ.',
    'salon.item1.title': 'Song ngữ Anh – Việt hoàn chỉnh',
    'salon.item1.desc': 'Chuyển toàn bộ màn hình chia tua, nhật ký sự kiện và báo cáo PDF cuối ngày giữa Tiếng Anh và Tiếng Việt chỉ với một chạm.',
    'salon.item2.title': 'Chạy ngoại tuyến & Sao lưu mã hóa',
    'salon.item2.desc': 'Mọi dữ liệu tua được lưu an toàn ngay trên máy. Xuất tệp sao lưu mã hóa AES-256 (.fairqbackup) bất cứ lúc nào.',
    'salon.item3.title': 'Quản lý chủ tiệm & Cổng thông tin thợ',
    'salon.item3.desc': 'Bảo vệ cài đặt chủ tiệm bằng mã PIN, quản lý bảng giá, xuất báo cáo PDF, và cổng riêng cho thợ chọn nhân vật & xem thành tích 30/60/90 ngày.',
    'salon.plate.p1': '12 nhân vật thợ dựng từ 3D sắc nét',
    'salon.plate.p1m': '6 mẫu nữ + 6 mẫu nam kèm chế độ đồng phục tiệm',
    'salon.plate.p2': 'Cá nhân hóa không gian tiệm của bạn',
    'salon.plate.p2m': '6 loại gạch sàn · 4 màu nan gỗ · 3 Bàn thờ Ông Địa · 7 đài phun nước động',
    'salon.plate.p3': 'Chế độ Động 24fps & Tĩnh tiết kiệm pin',
    'salon.plate.p3m': 'Chuyển đổi linh hoạt giữa sàn tiệm sinh động 24fps hoặc chế độ Tĩnh bất cứ lúc nào',
    'showcase.title': 'Tùy chỉnh không gian tiệm theo phong cách riêng',
    'showcase.subtitle': 'Kết hợp linh hoạt 6 loại gạch lát sàn, 4 màu nan gỗ tường, 3 mẫu Bàn thờ Ông Địa, 7 đài phun nước động và tối đa 12 nhân vật thợ.',
    'showcase.techs': '{n} thợ đang làm việc',
    'showcase.slide1.title': 'Sàn Gỗ Sồi Ấm & Nan Xám Hiện Đại',
    'showcase.slide2.title': 'Đá Cẩm Thạch Kem & Nan Xanh Bạc Hà',
    'showcase.slide3.title': 'Gạch Ca-rô Hồng Phấn & Nan Be Ấm',
    'showcase.slide4.title': 'Gạch Đá Phiến Xám & Nan Gỗ Sồi',
    'showcase.slide5.title': 'Đá Travertine Cát & Đài Sen Gốm Kem',
    'cta.title': 'Mang sự công bằng và nhẹ nhàng đến quầy lễ tân',
    'cta.subtitle': 'Thiết lập cho cả tiệm chỉ trong chưa đầy hai phút—song ngữ Anh – Việt hoàn chỉnh, chạy ngoại tuyến 100% và miễn phí cho tối đa 5 thợ.',
    'faq.title': 'Câu hỏi thường gặp từ chủ tiệm nail',
    'faq.subtitle': 'Giải đáp đơn giản, dễ hiểu—không cần rành công nghệ.',
    'faq.q1': 'FairQ thực sự giúp gì cho tiệm của tôi?',
    'faq.a1': 'Ứng dụng thay thế tờ giấy hoặc bảng ghi tua truyền thống. Mỗi khi có khách vào, FairQ chỉ rõ ai đến lượt tiếp theo để mọi thợ đều được chia đều, không còn tranh cãi.',
    'faq.q2': 'Ứng dụng tính ai đi tua tiếp theo bằng cách nào?',
    'faq.a2': 'Mỗi $10 tiền dịch vụ bằng 1.0 điểm. Ai ít điểm nhất sẽ đi tiếp theo. Nếu hai người bằng điểm nhau, người ngồi đợi lâu hơn sẽ đi trước.',
    'faq.q3': 'Tôi có cần Wi-Fi hay mạng internet để chạy không?',
    'faq.a3': 'Không! FairQ chạy ngoại tuyến 100%. Ngay cả khi Wi-Fi tiệm bị rớt vào thứ Bảy đông khách, bảng chia tua vẫn chạy bình thường.',
    'faq.q4': 'Thợ của tôi có thể dùng bằng Tiếng Việt và Tiếng Anh không?',
    'faq.a4': 'Có. Chỉ cần chạm nút ngôn ngữ ở góc trên, toàn bộ nút bấm, tên dịch vụ và báo cáo sẽ đổi ngay giữa Tiếng Anh và Tiếng Việt.',
    'faq.q5': 'Nếu thợ làm nửa chừng rồi chuyển khách cho người khác thì sao?',
    'faq.a5': 'Chạm nút Chuyển, chọn người nhận rồi kéo thanh chia tiền theo đô la. Cả hai thợ sẽ nhận đúng số điểm tương ứng.',
    'faq.q6': 'Khách hẹn hoặc thợ đi làm trễ được tính như thế nào?',
    'faq.a6': 'Bạn có thể bật quy tắc điểm cho khách hẹn và thợ đi trễ trong Cài đặt Chủ tiệm. Cài một lần là FairQ tự động tính chính xác mỗi ngày.',
    'faq.q7': 'Thợ có cần tải app về điện thoại riêng của họ không?',
    'faq.a7': 'Không. Bạn chỉ cần một chiếc iPad hoặc iPhone đặt ở quầy lễ tân. Mọi lượt tua, giờ nghỉ và điểm số của cả tiệm đều quản lý ngay tại đó.',
    'faq.q8': 'Thợ có tự ý sửa điểm hoặc đổi cài đặt được không?',
    'faq.a8': 'Không. Mục Quản lý Chủ tiệm được khóa bằng mã PIN 6 số bí mật chỉ mình bạn biết, nên không ai tự sửa luật hay xóa tua được.',
    'faq.q9': 'Cuối ngày đóng cửa tiệm tôi có phải ngồi xóa lại từ đầu không?',
    'faq.a9': 'Không cần! Bạn có thể lưu hoặc in báo cáo PDF cuối ngày, rồi đúng nửa đêm FairQ tự động đưa điểm mọi người về 0 cho ngày mới.',
    'faq.q10': 'Dùng thử có tốn phí không?',
    'faq.a10': 'Miễn phí hoàn toàn cho tiệm có tối đa 5 thợ—không cần thẻ ngân hàng. Bạn chỉ cần nâng cấp khi tiệm có nhiều thợ hơn.',
    'flip.to_avatars': 'Chạm để lật thẻ →',
    'flip.to_ledger': '← Chạm để lật lại',
    'footer.tagline': 'Chia tua công bằng, nhẹ nhàng cho tiệm nail hiện đại—thiết kế cho iPad và iPhone dùng chung tại quầy.',
    'footer.badge': 'iOS 15+ · Không cần tài khoản đám mây',
    'footer.trust1.title': 'Ngoại tuyến 100%',
    'footer.trust1.desc': 'Lưu SQLite tại máy—chạy mượt ngay cả khi mất Wi-Fi',
    'footer.trust2.title': 'Sao lưu mã hóa AES-256',
    'footer.trust2.desc': 'Khóa Chủ tiệm bằng PIN & bảo mật Keychain trên thiết bị',
    'footer.trust3.title': 'Song ngữ Anh – Việt chuẩn xác',
    'footer.trust3.desc': 'Mọi nút bấm, nhật ký ca & báo cáo PDF đều có 2 ngôn ngữ',
    'footer.col1.title': 'Thiết kế vì sự công bằng',
    'footer.col1.i1': 'Bảng điểm $10 = 1.0 điểm minh bạch',
    'footer.col1.i2': 'Chuyển khách chia tiền trực tiếp',
    'footer.col1.i3': 'Tự động đặt lại sạch sẽ lúc nửa đêm',
    'footer.col1.i4': 'Xuất báo cáo PDF tổng kết ca',
    'footer.col2.title': 'Tài nguyên',
    'footer.faq_link': 'Câu hỏi thường gặp',
    'footer.privacy': 'Quyền riêng tư',
    'footer.copy': 'iOS 15+ (iPad & iPhone) · Sắp có Android · Dữ liệu lưu tại máy, riêng tư',
    'common.close': 'Đóng',
    'privacy.title': 'Chính sách Quyền riêng tư',
    'privacy.intro': 'Nail Salon FairQ được thiết kế để giữ mọi hoạt động hằng ngày của tiệm bạn luôn riêng tư, nhanh chóng và hoàn toàn thuộc quyền kiểm soát của bạn.',
    'privacy.h1': 'Lưu trữ hoàn toàn tại máy (Local-First)',
    'privacy.p1': 'Mọi nhật ký chia tua, danh sách thợ, bảng giá dịch vụ và báo cáo ca làm việc đều được lưu trực tiếp trên iPad hoặc iPhone của bạn bằng cơ sở dữ liệu SQLite nội bộ.',
    'privacy.h2': 'Không tài khoản đám mây, không theo dõi',
    'privacy.p2': 'FairQ không yêu cầu đăng nhập tài khoản đám mây, không thu thập thông tin cá nhân khách hàng và hoàn toàn không chứa trình theo dõi hay quảng cáo bên thứ ba.',
    'privacy.h3': 'Sao lưu mã hóa AES-256',
    'privacy.p3': 'Khi bạn xuất tệp sao lưu .fairqbackup, dữ liệu được mã hóa AES-256 ngay trên thiết bị trước khi bạn chọn nơi lưu hoặc chia sẻ.',
    'privacy.h4': 'Bảo vệ cài đặt bằng mã PIN',
    'privacy.p4': 'Mã PIN Chủ tiệm và khóa bảo mật của bạn được lưu giữ an toàn trong Keychain nội bộ của thiết bị.',
    // Dynamic demo strings
    'stat.served': 'Đã làm: {n}',
    'stat.busy': 'Đang làm: {n}',
    'stat.idle': 'Rảnh: {n}',
    'stat.late': 'Trễ: {n}',
    'stat.upnext': 'TIẾP THEO: {name}',
    'stat.everyone_busy': 'Mọi người đều đang làm!',
    'modal.assign.walkin': 'Khách vãng lai',
    'modal.assign.appt': 'Khách hẹn',
    'modal.assign.to': 'Chia cho',
    'modal.assign.services': 'Chọn dịch vụ',
    'modal.assign.override_section': 'Điều chỉnh điểm thủ công',
    'modal.assign.override_toggle': 'Sửa điểm gốc',
    'modal.assign.override_preview': '{name} sẽ nhận {final} điểm thay vì {base} điểm',
    'modal.assign.appt_note': 'Giảm điểm khách hẹn: -20%',
    'modal.transfer.title': 'Chuyển khách',
    'modal.transfer.recipient': 'Người nhận',
    'modal.transfer.split': 'Chia doanh thu',
    'modal.transfer.summary': '{source} giữ: ${kept} | {recipient} nhận: ${transferred}',
    'modal.clockin.title': 'Vào ca',
    'modal.clockin.all_in': 'Tất cả thợ Demo đã vào ca.',
    'toast.fed': 'Đã cho cá ăn (còn {left} lần trong giờ này)',
    'toast.full': 'Cá đã no! Tối đa 7 lần/giờ',
    'toast.appstore': 'Nail Salon FairQ bản iOS sẽ sớm phát hành trên App Store.',
    'event.ready': 'Bản Demo Lotus Nail & Spa đã sẵn sàng — bấm Nhận khách để thử.',
    'event.started': '{tech} bắt đầu làm {service}',
    'event.finished': '{tech} hoàn tất {service} (+{pts} điểm)',
    'event.transfer': '{source} chuyển {service} cho {target} (${kept}/${got})',
    'event.break': '{tech} tạm nghỉ giải lao',
    'event.return': '{tech} đã quay lại làm việc',
    'event.clockin': '{tech} đã vào ca',
  },
};

const CATALOG = [
  { id: 's1', name: 'Classic Manicure', nameVi: 'Làm móng tay cơ bản', price: 25, station: 'nailDesk' },
  { id: 's2', name: 'Gel Manicure', nameVi: 'Sơn gel tay', price: 40, station: 'nailDesk' },
  { id: 's3', name: 'Acrylic Full Set', nameVi: 'Đắp bột Acrylic', price: 55, station: 'nailDesk' },
  { id: 's4', name: 'Classic Pedicure', nameVi: 'Làm móng chân cơ bản', price: 35, station: 'pedicure' },
  { id: 's5', name: 'Deluxe Spa Pedicure', nameVi: 'Chăm sóc chân Spa', price: 55, station: 'pedicure' },
  { id: 's6', name: 'Nail Art Design', nameVi: 'Vẽ móng nghệ thuật', price: 15, station: 'nailDesk' },
];

function svcName(svc) {
  if (!svc) return '';
  return lang === 'vi' && svc.nameVi ? svc.nameVi : svc.name;
}

let lang = 'en';
function t(key, params = {}) {
  let str = (I18N[lang] && I18N[lang][key]) || I18N.en[key] || key;
  for (const [k, v] of Object.entries(params)) {
    str = str.replaceAll(`{${k}}`, String(v));
  }
  return str;
}

function fmtTenths(tenths) {
  return (tenths / 10).toFixed(1);
}

// ============================================================
// 1. Demo Queue State
// ============================================================
function createInitialState() {
  return {
    servedCount: 0,
    highlightId: null,
    latestEvent: { key: 'event.ready', params: {} },
    techs: [
      { id: 't1', name: 'Kevin',  presetId: 'tech_m_01', state: 'idle', ptsTenths: 0,  idleSince: 1, station: null, service: null, clockedIn: true },
      { id: 't2', name: 'Tina',   presetId: 'tech_f_02', state: 'busy', ptsTenths: 25, idleSince: 2, station: { type: 'nailDesk', index: 0 }, service: { name: 'Classic Manicure', nameVi: 'Làm móng tay cơ bản', price: 25, tenths: 25 }, clockedIn: true },
      { id: 't3', name: 'Hannah', presetId: 'tech_f_03', state: 'busy', ptsTenths: 55, idleSince: 3, station: { type: 'pedicure', index: 0 }, service: { name: 'Deluxe Spa Pedicure', nameVi: 'Chăm sóc chân Spa', price: 55, tenths: 55 }, clockedIn: true },
      { id: 't4', name: 'Bebe',   presetId: 'tech_f_01', state: 'idle', ptsTenths: 20, idleSince: 4, station: null, service: null, clockedIn: false },
    ],
    waitingClients: ['client_f_01'],
    clockSeq: 10,
  };
}

let demo = createInitialState();

// ============================================================
// 2. Floor Engine Configuration & Assets
// ============================================================
const floorConfig = {
  tile: 'travertine_sand',
  slats: 'sage_green',
  altar: 'honey_oak',
  fountain: 'zen_bamboo',
  mode: 'live',
  turnedOffSconces: new Set(),
};

const furnSprites = {};
const charSprites = {};
const inflightLoads = new Map();
let furnManifest = null;
let charManifest = null;
let manifestsPromise = null;

function loadImage(src) {
  if (inflightLoads.has(src)) return inflightLoads.get(src);
  const p = new Promise((resolve) => {
    const img = new Image();
    img.decoding = 'async';
    img.onload = () => resolve(img);
    img.onerror = () => resolve(null);
    img.src = src;
  });
  inflightLoads.set(src, p);
  return p;
}

function loadManifests() {
  if (!manifestsPromise) {
    manifestsPromise = Promise.all([
      fetch('assets/sprites/furniture_manifest.json').then((r) => r.json()),
      fetch('assets/sprites/characters_manifest.json').then((r) => r.json()),
    ]).then(([fm, cm]) => {
      furnManifest = fm;
      charManifest = cm;
      return { fm, cm };
    });
  }
  return manifestsPromise;
}

async function loadFurnitureByIds(ids) {
  const { fm } = await loadManifests();
  const targetIds = ids || Object.keys(fm);
  const jobs = [];
  for (const fid of targetIds) {
    const entry = fm[fid];
    if (!entry) continue;
    for (const [ang, meta] of Object.entries(entry.angles)) {
      const k = `${fid}_${ang}`;
      if (furnSprites[k]) continue;
      jobs.push(loadImage(meta.file).then((img) => {
        if (img) furnSprites[k] = { img, ...meta };
      }));
    }
  }
  await Promise.all(jobs);
}

async function loadCharSpec(cat, cid, anim, ang) {
  const { cm } = await loadManifests();
  const canon = ang === 'SW' ? 'SE' : ang === 'NE' ? 'NW' : ang;
  const spec = cm[cat]?.[cid]?.[anim]?.[canon];
  const k = `${cat}_${cid}_${anim}_${canon}`;
  if (!spec || charSprites[k]) return;
  const img = await loadImage(spec.file);
  if (img) charSprites[k] = { img, ...spec };
}

async function loadFishAssets() {
  const { cm } = await loadManifests();
  const jobs = [];
  for (const [fid, angs] of Object.entries(cm.fish || {})) {
    for (const [ang, spec] of Object.entries(angs)) {
      const k = `fish_${fid}_${ang}`;
      if (charSprites[k]) continue;
      jobs.push(loadImage(spec.file).then((img) => {
        if (img) charSprites[k] = { img, ...spec };
      }));
    }
  }
  await Promise.all(jobs);
}

async function loadSlideAssets(slide) {
  const furnIds = [
    'floor_tile_oak_plank', 'wall_sconce_classic', 'wall_mirror_oval', 'wall_window_sunlit',
    'wall_art_zen', 'wall_polish_rack', 'waiting_rug_circular',
    'plant_potted_monstera', 'plant_potted_tall_leafy', 'plant_potted_broadleaf',
    'pedicure_side_caddy', 'pedicure_platform_module', 'pedicure_chair_basin', 'pedicure_tech_stool',
    'nail_tech_stool', 'nail_desk_unit', 'nail_client_chair', 'waiting_massage_chair',
    'reception_desk', 'reception_flower_vase', 'reception_pos_tablet',
    'fish_tank_cabinet_base', 'aquarium_plant_cluster',
  ];
  if (slide.altar && slide.altar !== 'none') furnIds.push(`altar_ong_dia_${slide.altar}`);
  if (slide.fountain && slide.fountain !== 'none') furnIds.push(`fountain_${slide.fountain}`);

  const jobs = [loadFurnitureByIds(furnIds), loadFishAssets()];
  for (const b of slide.busy) {
    if (b.station.type === 'pedicure') {
      jobs.push(loadCharSpec('clients', 'client_f_01', 'seated_pedi', 'SW'));
      jobs.push(loadCharSpec('techs', b.presetId, 'seated_work', 'NE'));
    } else {
      jobs.push(loadCharSpec('clients', 'client_m_01', 'seated_nail', 'NE'));
      jobs.push(loadCharSpec('techs', b.presetId, 'seated_work', 'SW'));
    }
  }
  for (const cid of slide.waiting) {
    jobs.push(loadCharSpec('clients', cid, 'seated_waiting', 'SW'));
  }
  for (const r of slide.roam) {
    jobs.push(loadCharSpec('techs', r.presetId, r.anim, r.facing));
  }
  await Promise.all(jobs);
}

let allDemoAssetsPromise = null;
function loadAllDemoAssets() {
  if (allDemoAssetsPromise) return allDemoAssetsPromise;
  allDemoAssetsPromise = (async () => {
    const { cm } = await loadManifests();
    const jobs = [loadFurnitureByIds(null), loadFishAssets()];
    for (const cat of ['techs', 'clients']) {
      for (const [cid, anims] of Object.entries(cm[cat] || {})) {
        for (const [anim, angs] of Object.entries(anims)) {
          for (const ang of Object.keys(angs)) {
            jobs.push(loadCharSpec(cat, cid, anim, ang));
          }
        }
      }
    }
    await Promise.all(jobs);
  })();
  return allDemoAssetsPromise;
}

// ============================================================
// 3. Isometric Layout & Free-Roam + Aquarium Simulation
// ============================================================
const ROOM_W = 14;
const ROOM_H = 9;
const WALL_H = 290;
const SLAB_H = 16;

function isoToScreen(tx, ty) {
  return { x: (tx - ty) * 64, y: (tx + ty) * 32 };
}

function buildLayout() {
  const pediStations = [0, 1].map((i) => ({ index: i, pos: isoToScreen(1.85 + i * 2.2, 1.55) }));
  const pediCaddies = [isoToScreen(1.85 + 1.1, 1.35)];
  const nailStations = [
    { index: 0, pos: isoToScreen(2.15, 6.35) },
    { index: 1, pos: isoToScreen(4.65, 6.35) },
  ];
  const aquariumTx = 6.95;
  const aquariumTy = 4.25;
  const aquariumPos = isoToScreen(aquariumTx, aquariumTy);
  const altarPos = isoToScreen(aquariumTx + 0.15, aquariumTy + 1.95);
  const waitingStartTx = 9.35;
  const waitingChairs = [0, 1].map((i) => ({ index: i, pos: isoToScreen(waitingStartTx + i * 1.75, 1.65) }));
  const rugPos = isoToScreen(11.0, 6.25);
  const receptionPos = { x: rugPos.x + 10, y: rugPos.y + 7 };
  const fountainPos = isoToScreen(ROOM_W - 0.85, 1.25);

  const cornerPlants = [
    { id: 'plant_potted_monstera', ang: 'SE', pos: isoToScreen(0.75, 0.75), scale: 1.4 },
    { id: 'plant_potted_tall_leafy', ang: 'SE', pos: isoToScreen(0.75, ROOM_H - 0.95), scale: 1.4 },
    { id: 'plant_potted_broadleaf', ang: 'SE', pos: isoToScreen(7.05, 0.85), scale: 1.4 },
  ];

  // Free-roam navigation graph (clears pedicure stools at ty~3.0 and routes around south of fish tank)
  const eastTx = aquariumTx + 1.9;
  const roamNodes = [
    isoToScreen(1.55, 4.15),                   // 0 upper west (clear of pedi stools & nail desks)
    isoToScreen(5.35, 4.15),                   // 1 upper center
    isoToScreen(5.35, 5.45),                   // 2 aquarium west
    isoToScreen(5.35, 8.15),                   // 3 south center
    isoToScreen(1.55, 8.15),                   // 4 south west
    isoToScreen(eastTx, 3.35),                 // 5 aquarium NE / waiting entry
    isoToScreen(eastTx, 4.65),                 // 6 aquarium east
    isoToScreen(eastTx, 8.15),                 // 7 south east (clear of altar & reception)
    isoToScreen(waitingStartTx, 3.55),         // 8 waiting chair 0
    isoToScreen(waitingStartTx + 1.75, 3.55),  // 9 waiting chair 1
  ];
  const roamEdges = [
    [1],        // 0
    [0, 2],     // 1 (no direct crossing over fish tank!)
    [1, 3],     // 2
    [2, 4, 7],  // 3
    [3],        // 4
    [6, 8],     // 5
    [5, 7, 8],  // 6
    [3, 6],     // 7
    [5, 6, 9],  // 8
    [8],        // 9
  ];

  const top = isoToScreen(0, 0);
  const right = isoToScreen(ROOM_W, 0);
  const left = isoToScreen(0, ROOM_H);
  const bottom = isoToScreen(ROOM_W, ROOM_H);
  const bounds = {
    minX: left.x - 14,
    maxX: right.x + 14,
    minY: top.y - WALL_H - 12,
    maxY: bottom.y + 16,
  };

  return {
    pediStations, pediCaddies, nailStations, aquariumPos, altarPos,
    waitingChairs, rugPos, receptionPos, fountainPos, cornerPlants,
    roamNodes, roamEdges, bounds,
  };
}

const layout = buildLayout();

// Aquarium simulation
const aquarium = {
  fishes: [
    { species: 'fish_gold',   x: 0.28, y: 0.42, v: 0.35, vx: 0.14,  vy: 0.02, scale: 0.27, phase: 0 },
    { species: 'fish_blue',   x: 0.65, y: 0.56, v: 0.68, vx: -0.13, vy: -0.02, scale: 0.29, phase: 1.5 },
    { species: 'fish_yellow', x: 0.48, y: 0.32, v: 0.52, vx: 0.11,  vy: 0.015, scale: 0.26, phase: 3.1 },
    { species: 'fish_gold',   x: 0.78, y: 0.48, v: 0.25, vx: -0.10, vy: 0.01, scale: 0.25, phase: 4.4 },
    { species: 'fish_blue',   x: 0.18, y: 0.62, v: 0.80, vx: 0.12,  vy: -0.015, scale: 0.24, phase: 2.2 },
  ],
  pellets: [],
  bubbles: Array.from({ length: 9 }, (_, i) => ({ x: 0.15 + i * 0.09, y: Math.random(), v: 0.25 + (i % 3) * 0.25, r: 1.6 + (i % 3) * 0.7 })),
  feedTimestamps: [],
};

// Free-roam agents & reactions
const agents = new Map();
const ambientMap = new Map();
const tapReactionMap = new Map();
const cooldowns = new Map();
const floatingHearts = [];

function isoFacing(dx, dy) {
  if (dy >= 0) return dx >= 0 ? 'SE' : 'SW';
  return dx >= 0 ? 'NE' : 'NW';
}

function stepSimulation(elapsed, dt) {
  // Aquarium step
  for (const b of aquarium.bubbles) {
    b.y -= dt * 0.22;
    if (b.y < 0.05) b.y = 0.92;
  }
  for (const p of aquarium.pellets) {
    p.y += dt * 0.22;
  }
  aquarium.pellets = aquarium.pellets.filter((p) => p.y < 0.88);

  for (const f of aquarium.fishes) {
    f.phase += dt * 5.2;
    if (aquarium.pellets.length > 0) {
      const target = aquarium.pellets[0];
      const dx = target.x - f.x;
      const dy = target.y - f.y;
      const d = Math.hypot(dx, dy);
      if (d < 0.06) {
        aquarium.pellets.shift();
        f.scale = Math.min(0.45, f.scale + 0.025);
      } else {
        f.vx += ((dx / d) * 0.28 - f.vx) * Math.min(1, dt * 3);
        f.vy += ((dy / d) * 0.22 - f.vy) * Math.min(1, dt * 3);
      }
    }
    f.x += f.vx * dt;
    f.y += f.vy * dt + Math.sin(f.phase * 0.4) * 0.0008;
    if (f.x < 0.12) { f.x = 0.12; f.vx = Math.abs(f.vx); }
    if (f.x > 0.88) { f.x = 0.88; f.vx = -Math.abs(f.vx); }
    if (f.y < 0.18) { f.y = 0.18; f.vy = Math.abs(f.vy); }
    if (f.y > 0.78) { f.y = 0.78; f.vy = -Math.abs(f.vy); }
  }

  // Idle technician free roam
  const idleTechs = demo.techs.filter((t) => t.clockedIn && t.state === 'idle');
  const speed = 72;

  idleTechs.forEach((tech, idx) => {
    let ag = agents.get(tech.id);
    if (!ag) {
      const start = (idx * 3) % layout.roamNodes.length;
      const next = layout.roamEdges[start][0];
      const sp = layout.roamNodes[start];
      const np = layout.roamNodes[next];
      ag = { pos: { ...sp }, from: start, to: next, prev: start, facing: isoFacing(np.x - sp.x, np.y - sp.y), pause: idx * 0.4, anim: 'walk' };
      agents.set(tech.id, ag);
    }

    const tap = tapReactionMap.get(tech.id);
    if (tap && elapsed >= tap.end) tapReactionMap.delete(tech.id);
    const amb = ambientMap.get(tech.id);
    if (amb && (elapsed >= amb.end || tapReactionMap.has(tech.id))) ambientMap.delete(tech.id);

    if (tapReactionMap.has(tech.id)) {
      const tr = tapReactionMap.get(tech.id);
      ag.facing = 'SE';
      ag.anim = tr.anim;
      return;
    }
    if (ambientMap.has(tech.id)) {
      const ab = ambientMap.get(tech.id);
      ag.facing = ab.facing;
      ag.anim = ab.anim;
      return;
    }

    if (ag.pause > 0) {
      ag.pause = Math.max(0, ag.pause - dt);
      ag.anim = 'idle';
      return;
    }

    const target = layout.roamNodes[ag.to];
    const dx = target.x - ag.pos.x;
    const dy = target.y - ag.pos.y;
    const dist = Math.hypot(dx, dy);
    const step = speed * dt;
    if (dist <= Math.max(1, step)) {
      ag.pos = { ...target };
      const arrived = ag.to;
      const neighbors = layout.roamEdges[arrived];
      const forward = neighbors.filter((n) => n !== ag.from);
      const pool = forward.length ? forward : neighbors;
      ag.prev = ag.from;
      ag.from = arrived;
      ag.to = pool[Math.floor(Math.random() * pool.length)];
      ag.pause = Math.random() < 0.42 ? 0.9 + Math.random() * 1.8 : 0;
      ag.anim = ag.pause > 0 ? 'idle' : 'walk';
    } else {
      ag.pos.x += (dx / dist) * step;
      ag.pos.y += (dy / dist) * step;
      ag.facing = isoFacing(dx, dy);
      ag.anim = 'walk';
    }
  });

  // Ambient interactions: tech-to-tech wave, waiting-client wave, aquarium air-kiss
  for (let i = 0; i < idleTechs.length; i++) {
    const ti = idleTechs[i];
    const ai = agents.get(ti.id);
    if (!ai || tapReactionMap.has(ti.id) || ambientMap.has(ti.id)) continue;

    // 1. Tech-to-tech mutual wave
    let triggered = false;
    for (let j = i + 1; j < idleTechs.length; j++) {
      const tj = idleTechs[j];
      const aj = agents.get(tj.id);
      if (!aj || tapReactionMap.has(tj.id) || ambientMap.has(tj.id)) continue;
      const key = `tech:${ti.id}|${tj.id}`;
      if (elapsed < (cooldowns.get(key) || 0)) continue;
      const dx = aj.pos.x - ai.pos.x;
      const dy = aj.pos.y - ai.pos.y;
      if (Math.hypot(dx, dy) <= 112) {
        ambientMap.set(ti.id, { end: elapsed + 1.85, facing: isoFacing(dx, dy), anim: 'wave' });
        ambientMap.set(tj.id, { end: elapsed + 1.85, facing: isoFacing(-dx, -dy), anim: 'wave' });
        cooldowns.set(key, elapsed + 22);
        triggered = true;
        break;
      }
    }
    if (triggered) continue;

    // 2. Waiting client wave
    for (let c = 0; c < demo.waitingClients.length; c++) {
      const key = `client:${ti.id}|${c}`;
      if (elapsed < (cooldowns.get(key) || 0)) continue;
      const wp = layout.waitingChairs[c].pos;
      const dx = wp.x - ai.pos.x;
      const dy = wp.y - ai.pos.y;
      if (Math.hypot(dx, dy) <= 135) {
        ambientMap.set(ti.id, { end: elapsed + 1.7, facing: isoFacing(dx, dy), anim: 'wave' });
        cooldowns.set(key, elapsed + 24);
        triggered = true;
        break;
      }
    }
    if (triggered) continue;

    // 3. Aquarium air-kiss + floating heart
    const aqKey = `aq:${ti.id}`;
    if (elapsed >= (cooldowns.get(aqKey) || 0)) {
      const aqT = { x: layout.aquariumPos.x + 20, y: layout.aquariumPos.y - 42 };
      const dx = aqT.x - ai.pos.x;
      const dy = aqT.y - ai.pos.y;
      if (Math.hypot(dx, dy) <= 155) {
        ambientMap.set(ti.id, { end: elapsed + 1.9, facing: isoFacing(dx, dy), anim: 'air_kiss' });
        cooldowns.set(aqKey, elapsed + 30);
        floatingHearts.push({ x: ai.pos.x, y: ai.pos.y - 98, start: elapsed, dur: 1.9 });
      }
    }
  }
}

// ============================================================
// 4. 2.5D Isometric Canvas Renderer
// ============================================================
const floorCanvas = document.getElementById('demo-floor-canvas');
const fctx = floorCanvas ? floorCanvas.getContext('2d') : null;
let floorCamera = { scale: 0.65, ox: 0, oy: 0 };

function wallPoint(tx, ty, liftY) {
  const b = isoToScreen(tx, ty);
  return { x: b.x, y: b.y - liftY };
}

function getSconces() {
  return [
    { id: 'l0', pos: wallPoint(0, ROOM_H * 0.71, 150), ang: 'SE' },
    { id: 'l1', pos: wallPoint(0, ROOM_H * 0.45, 150), ang: 'SE' },
    { id: 'r0', pos: wallPoint(1.8, 0, 172), ang: 'SW' },
    { id: 'r1', pos: wallPoint(4.6, 0, 172), ang: 'SW' },
  ];
}

function drawSprite(ctx, key, x, y, scale = 1, flipX = false) {
  const sp = furnSprites[key];
  if (!sp) return;
  const dw = sp.w * scale;
  const dh = sp.h * scale;
  const px = sp.pivot_px.x * scale;
  const py = sp.pivot_px.y * scale;
  ctx.save();
  if (flipX) {
    ctx.translate(x, y - py);
    ctx.scale(-1, 1);
    ctx.drawImage(sp.img, -(dw - px), 0, dw, dh);
  } else {
    ctx.drawImage(sp.img, x - px, y - py, dw, dh);
  }
  ctx.restore();
}

function drawCharFrame(ctx, cat, id, anim, angle, x, y, elapsed, fpsOverride = null, loop = true) {
  let canon = angle;
  let flipX = false;
  if (angle === 'SW') { canon = 'SE'; flipX = true; }
  if (angle === 'NE') { canon = 'NW'; flipX = true; }
  const sheet = charSprites[`${cat}_${id}_${anim}_${canon}`];
  if (!sheet || !charManifest) return;
  const fps = fpsOverride || sheet.fps || 12;
  const rawIdx = Math.max(0, Math.floor(elapsed * fps));
  const frameCount = Math.max(1, sheet.frame_count);
  const frameIdx = loop ? (rawIdx % frameCount) : Math.min(rawIdx, frameCount - 1);
  const sx = frameIdx * sheet.frame_w;
  const pivX = charManifest.pivot_px.x / 2;
  const pivY = charManifest.pivot_px.y / 2;
  ctx.save();
  if (flipX) {
    ctx.translate(x, y - pivY);
    ctx.scale(-1, 1);
    ctx.drawImage(sheet.img, sx, 0, sheet.frame_w, sheet.frame_h, -(sheet.frame_w - pivX), 0, sheet.frame_w, sheet.frame_h);
  } else {
    ctx.drawImage(sheet.img, sx, 0, sheet.frame_w, sheet.frame_h, x - pivX, y - pivY, sheet.frame_w, sheet.frame_h);
  }
  ctx.restore();
}

function drawRoomArchitecture(ctx) {
  const top = isoToScreen(0, 0);
  const right = isoToScreen(ROOM_W, 0);
  const left = isoToScreen(0, ROOM_H);
  const bottom = isoToScreen(ROOM_W, ROOM_H);
  const topT = { x: top.x, y: top.y - WALL_H };
  const leftT = { x: left.x, y: left.y - WALL_H };
  const rightT = { x: right.x, y: right.y - WALL_H };

  const slabColors = {
    oak_plank:       ['#DFC097', '#C49A6C', '#A87D52'],
    cream_marble:    ['#F3EBDF', '#DED2C1', '#C7B9A5'],
    blush_checker:   ['#F5E8E1', '#DEC9C0', '#C7AFA5'],
    slate_porcelain: ['#707479', '#5A5E63', '#484C51'],
    sage_ceramic:    ['#CFD9CF', '#B2BEB2', '#98A699'],
    travertine_sand: ['#E8DCC8', '#CFC0A9', '#B7A68D'],
  }[floorConfig.tile] || ['#DFC097', '#C49A6C', '#A87D52'];

  const slatColors = {
    warm_oak:   ['#CC9C6C', '#946840'],
    space_gray: ['#60646C', '#383C42'],
    sage_green: ['#5E7A74', '#364842'],
    warm_beige: ['#D9CEC1', '#9C8E7E'],
  }[floorConfig.slats] || ['#60646C', '#383C42'];

  // Floor diamond + tiles
  ctx.save();
  ctx.beginPath();
  ctx.moveTo(top.x, top.y);
  ctx.lineTo(right.x, right.y);
  ctx.lineTo(bottom.x, bottom.y);
  ctx.lineTo(left.x, left.y);
  ctx.closePath();
  ctx.fillStyle = slabColors[0];
  ctx.fill();
  ctx.clip();

  if (floorConfig.tile === 'oak_plank' && furnSprites['floor_tile_oak_plank_SE']) {
    const sp = furnSprites['floor_tile_oak_plank_SE'].img;
    for (let tx = 0; tx < ROOM_W; tx++) {
      for (let ty = 0; ty < ROOM_H; ty++) {
        const c = isoToScreen(tx + 0.5, ty + 0.5);
        ctx.drawImage(sp, c.x - 64, c.y - 36.5, 128, 73);
      }
    }
  } else {
    // Procedural tile renderers matching iOS SalonFloorView
    for (let tx = 0; tx < ROOM_W; tx++) {
      for (let ty = 0; ty < ROOM_H; ty++) {
        const pN = isoToScreen(tx, ty);
        const pE = isoToScreen(tx + 1, ty);
        const pS = isoToScreen(tx + 1, ty + 1);
        const pW = isoToScreen(tx, ty + 1);
        ctx.beginPath();
        ctx.moveTo(pN.x, pN.y); ctx.lineTo(pE.x, pE.y); ctx.lineTo(pS.x, pS.y); ctx.lineTo(pW.x, pW.y);
        ctx.closePath();
        if (floorConfig.tile === 'blush_checker') {
          ctx.fillStyle = (tx + ty) % 2 === 0 ? '#FAF4EC' : '#ECD7CE';
        } else if (floorConfig.tile === 'slate_porcelain') {
          ctx.fillStyle = ['#707479', '#686C71', '#76797D', '#6C7074'][(tx * 7 + ty * 3) % 4];
        } else if (floorConfig.tile === 'sage_ceramic') {
          ctx.fillStyle = ['#CFD9CF', '#C6D2C7', '#D5DED5', '#CAD5CB'][(tx * 5 + ty * 11) % 4];
        } else if (floorConfig.tile === 'travertine_sand') {
          ctx.fillStyle = ['#E8DCC8', '#E1D4BF', '#ECE2D0', '#E4D7C3'][(tx * 3 + ty * 7) % 4];
        } else {
          ctx.fillStyle = ['#F7F1E7', '#F2E9DC', '#F5EFE4', '#EFE6D8'][(tx * 3 + ty * 5) % 4];
        }
        ctx.fill();
      }
    }
    ctx.strokeStyle = floorConfig.tile === 'slate_porcelain' ? 'rgba(156,154,150,0.45)' : 'rgba(186,170,152,0.52)';
    ctx.lineWidth = 1;
    for (let tx = 1; tx < ROOM_W; tx++) {
      const a = isoToScreen(tx, 0), b = isoToScreen(tx, ROOM_H);
      ctx.beginPath(); ctx.moveTo(a.x, a.y); ctx.lineTo(b.x, b.y); ctx.stroke();
    }
    for (let ty = 1; ty < ROOM_H; ty++) {
      const a = isoToScreen(0, ty), b = isoToScreen(ROOM_W, ty);
      ctx.beginPath(); ctx.moveTo(a.x, a.y); ctx.lineTo(b.x, b.y); ctx.stroke();
    }
  }

  // Sunlit window floor patches
  [ROOM_H * 0.40, ROOM_H * 0.14].forEach((winTy) => {
    const a = isoToScreen(0.05, winTy - 0.45), b = isoToScreen(3.8, winTy - 0.18);
    const c = isoToScreen(3.8, winTy + 0.72), d = isoToScreen(0.05, winTy + 0.45);
    const grad = ctx.createLinearGradient(a.x, a.y, c.x, c.y);
    grad.addColorStop(0, 'rgba(255,235,163,0.38)');
    grad.addColorStop(1, 'rgba(255,235,163,0)');
    ctx.fillStyle = grad;
    ctx.beginPath();
    ctx.moveTo(a.x, a.y); ctx.lineTo(b.x, b.y); ctx.lineTo(c.x, c.y); ctx.lineTo(d.x, d.y);
    ctx.closePath();
    ctx.fill();
  });
  ctx.restore();

  // 3D Floor Slab Front Edges
  const drawPoly = (pts, fill, stroke = '#4A3528', lw = 1.8) => {
    ctx.beginPath();
    pts.forEach((p, i) => (i === 0 ? ctx.moveTo(p.x, p.y) : ctx.lineTo(p.x, p.y)));
    ctx.closePath();
    ctx.fillStyle = fill;
    ctx.fill();
    if (stroke) { ctx.strokeStyle = stroke; ctx.lineWidth = lw; ctx.stroke(); }
  };

  drawPoly([left, bottom, { x: bottom.x, y: bottom.y + SLAB_H }, { x: left.x, y: left.y + SLAB_H }], slabColors[1]);
  drawPoly([bottom, right, { x: right.x, y: right.y + SLAB_H }, { x: bottom.x, y: bottom.y + SLAB_H }], slabColors[2]);

  // Left Cream Wall + Baseboard
  drawPoly([left, top, topT, leftT], '#FFF9EE', '#4A3528', 2);
  drawPoly([left, top, { x: top.x, y: top.y - 12 }, { x: left.x, y: left.y - 12 }], '#EFE4D2', null);

  // Right Slatted Wall
  drawPoly([top, right, rightT, topT], slatColors[0], '#4A3528', 2);
  const slatN = 76;
  ctx.strokeStyle = slatColors[1];
  ctx.lineWidth = 1.1;
  ctx.globalAlpha = 0.62;
  for (let i = 1; i < slatN; i++) {
    const f = i / slatN;
    const bx = top.x + (right.x - top.x) * f;
    const by = top.y + (right.y - top.y) * f;
    ctx.beginPath(); ctx.moveTo(bx, by); ctx.lineTo(bx, by - WALL_H); ctx.stroke();
  }
  ctx.globalAlpha = 1;

  // 3D Cutaway Wall End-Faces & Top Caps (matching our iOS 3D wall thickness fix!)
  const capLift = 10;
  const lOutT = { x: leftT.x - 10, y: leftT.y - capLift + 5 };
  const lOutB = { x: left.x - 10, y: left.y + SLAB_H - capLift + 5 };
  drawPoly([leftT, lOutT, lOutB, { x: left.x, y: left.y + SLAB_H }], '#E4D7C4', '#4A3528', 1.8);

  const rOutT = { x: rightT.x + 10, y: rightT.y - capLift + 5 };
  const rOutB = { x: right.x + 10, y: right.y + SLAB_H - capLift + 5 };
  drawPoly([rightT, rOutT, rOutB, { x: right.x, y: right.y + SLAB_H }], '#D8CAB6', '#4A3528', 1.8);

  drawPoly([leftT, topT, { x: topT.x, y: topT.y - capLift }, lOutT], '#F0E6D6', '#4A3528', 1.6);
  drawPoly([topT, rightT, rOutT, { x: topT.x, y: topT.y - capLift }], '#F0E6D6', '#4A3528', 1.6);

  // Wall Fixtures & Toggleable Sconces
  const sconces = getSconces();
  const drawSconce = (s) => {
    if (!floorConfig.turnedOffSconces.has(s.id)) {
      const sx = s.pos.x + (s.ang === 'SW' ? -4 : 4);
      const sy = s.pos.y - 12;
      const g = ctx.createLinearGradient(sx, sy, sx, sy + 80);
      g.addColorStop(0, 'rgba(255,232,163,0.34)');
      g.addColorStop(0.5, 'rgba(255,232,163,0.13)');
      g.addColorStop(1, 'rgba(255,232,163,0)');
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.moveTo(sx - 10, sy); ctx.lineTo(sx + 10, sy); ctx.lineTo(sx + 36, sy + 80); ctx.lineTo(sx - 36, sy + 80);
      ctx.closePath();
      ctx.fill();
    }
    drawSprite(ctx, `wall_sconce_classic_${s.ang}`, s.pos.x, s.pos.y, 1);
  };

  drawSconce(sconces[0]);
  drawSprite(ctx, 'wall_mirror_oval_SE', wallPoint(0, ROOM_H * 0.58, 56).x, wallPoint(0, ROOM_H * 0.58, 56).y, 1);
  drawSconce(sconces[1]);
  drawSprite(ctx, 'wall_window_sunlit_SE', wallPoint(0, ROOM_H * 0.22, 28).x, wallPoint(0, ROOM_H * 0.22, 28).y, 1);

  drawSconce(sconces[2]);
  drawSconce(sconces[3]);
  drawSprite(ctx, 'wall_art_zen_SW', wallPoint(9.1, 0, 62).x, wallPoint(9.1, 0, 62).y, 1.2);
  drawSprite(ctx, 'wall_polish_rack_SW', wallPoint(12.45, 0, 58).x, wallPoint(12.45, 0, 58).y, 1.15);

  // Waiting Rug (flat on floor)
  drawSprite(ctx, 'waiting_rug_circular_SE', layout.rugPos.x, layout.rugPos.y, 1.12);
}

function drawAquarium(ctx, pos, elapsed) {
  const s = 1.15;
  const base = furnSprites['fish_tank_cabinet_base_SE'];
  if (!base) return;
  drawSprite(ctx, 'fish_tank_cabinet_base_SE', pos.x, pos.y, s);

  const ox = pos.x - base.pivot_px.x * s;
  const oy = pos.y - base.pivot_px.y * s;
  const p00 = { x: 12 * s, y: 187.5 * s };
  const p10 = { x: 198 * s, y: 94 * s };
  const p01 = { x: 66 * s, y: 217 * s };
  const tankH = 104 * s;
  const tp = (u, v, z) => ({
    x: ox + p00.x + u * (p10.x - p00.x) + v * (p01.x - p00.x),
    y: oy + p00.y + u * (p10.y - p00.y) + v * (p01.y - p00.y) - z * tankH,
  });

  // Plants (centered cleanly inside glass walls)
  [0.32, 0.53, 0.73].forEach((u) => {
    const pt = tp(u, 0.48, 0);
    drawSprite(ctx, 'aquarium_plant_cluster_SE', pt.x, pt.y, s * 0.9);
  });

  // Bubbles
  ctx.strokeStyle = 'rgba(255,255,255,0.65)';
  ctx.lineWidth = 1;
  for (const b of aquarium.bubbles) {
    const pt = tp(b.x, b.v, 1 - b.y);
    ctx.beginPath();
    ctx.arc(pt.x, pt.y, b.r, 0, Math.PI * 2);
    ctx.stroke();
  }

  // Fish
  for (const f of aquarium.fishes) {
    const pt = tp(f.x, f.v, 1 - f.y);
    const flip = f.vx < 0;
    const sheet = charSprites[`fish_${f.species}_SE`];
    if (!sheet) continue;
    const fi = Math.floor(f.phase) % Math.max(1, sheet.frame_count);
    const dw = sheet.frame_w * 0.5 * f.scale * s;
    const dh = sheet.frame_h * 0.5 * f.scale * s;
    ctx.save();
    ctx.translate(pt.x, pt.y);
    if (flip) ctx.scale(-1, 1);
    ctx.drawImage(sheet.img, fi * sheet.frame_w, 0, sheet.frame_w, sheet.frame_h, -dw / 2, -dh / 2, dw, dh);
    ctx.restore();
  }

  // Food pellets
  for (const p of aquarium.pellets) {
    const pt = tp(p.x, p.v, 1 - p.y);
    ctx.fillStyle = '#C47A38';
    ctx.beginPath(); ctx.arc(pt.x, pt.y, 3.2, 0, Math.PI * 2); ctx.fill();
  }
}

function drawFountain(ctx, pos, elapsed) {
  const idMap = {
    zen_bamboo: 'fountain_zen_bamboo_SW',
    lotus_ceramic: 'fountain_lotus_ceramic_SW',
    terracotta_urn: 'fountain_terracotta_urn_SW',
  };
  const key = idMap[floorConfig.fountain];
  if (!key) return;
  const s = 1.08;
  drawSprite(ctx, key, pos.x, pos.y, s);

  const pt = (dx, dy) => ({ x: pos.x + dx * s, y: pos.y + dy * s });
  const drawRipples = (c, minR, maxR, count) => {
    for (let k = 0; k < count; k++) {
      const t = (elapsed * 0.72 + k / count) % 1;
      const rx = (minR + (maxR - minR) * t) * s;
      const ry = rx * 0.46;
      ctx.strokeStyle = `rgba(255,255,255,${((1 - t) * 0.75).toFixed(2)})`;
      ctx.lineWidth = 1.2 * s;
      ctx.beginPath();
      ctx.ellipse(c.x, c.y, rx, ry, 0, 0, Math.PI * 2);
      ctx.stroke();
    }
  };
  const drawStream = (a, b, w, off) => {
    for (let k = 0; k < 3; k++) {
      const t0 = (elapsed * 1.9 + off + k / 3) % 1;
      const t1 = Math.min(1, t0 + 0.25);
      ctx.strokeStyle = `rgba(255,255,255,${(Math.sin(t0 * Math.PI) * 0.78).toFixed(2)})`;
      ctx.lineWidth = w * s;
      ctx.lineCap = 'round';
      ctx.beginPath();
      ctx.moveTo(a.x + (b.x - a.x) * t0, a.y + (b.y - a.y) * t0);
      ctx.lineTo(a.x + (b.x - a.x) * t1, a.y + (b.y - a.y) * t1);
      ctx.stroke();
    }
  };

  if (floorConfig.fountain === 'zen_bamboo') {
    const sp = pt(-20, -24);
    drawStream(pt(-11, -54), sp, 2.2, 0);
    drawRipples(sp, 7, 25, 3);
  } else if (floorConfig.fountain === 'lotus_ceramic') {
    drawStream(pt(-17, -91), pt(-18, -71), 1.8, 0);
    drawStream(pt(17, -91), pt(18, -71), 1.8, 0.35);
    drawStream(pt(-24, -62), pt(-26, -34), 2.0, 0.18);
    drawStream(pt(24, -62), pt(26, -34), 2.0, 0.58);
    drawRipples(pt(-26, -34), 5, 16, 2);
    drawRipples(pt(26, -34), 5, 16, 2);
  } else if (floorConfig.fountain === 'terracotta_urn') {
    drawStream(pt(-13, -82), pt(-15, -28), 2.0, 0);
    drawStream(pt(13, -82), pt(15, -28), 2.0, 0.45);
    drawRipples(pt(0, -24), 16, 40, 3);
  }
}

function renderFloor(elapsed) {
  if (!floorCanvas || !fctx) return;
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  const rect = floorCanvas.parentElement.getBoundingClientRect();
  const cw = Math.max(300, Math.floor(rect.width));
  const ch = Math.max(300, Math.floor(rect.height));
  if (floorCanvas.width !== cw * dpr || floorCanvas.height !== ch * dpr) {
    floorCanvas.width = cw * dpr;
    floorCanvas.height = ch * dpr;
  }

  fctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  fctx.fillStyle = '#FAF3E8';
  fctx.fillRect(0, 0, cw, ch);

  const b = layout.bounds;
  const scale = Math.min((cw - 24) / (b.maxX - b.minX), (ch - 24) / (b.maxY - b.minY));
  const ox = cw / 2 - ((b.minX + b.maxX) / 2) * scale;
  const oy = ch / 2 - ((b.minY + b.maxY) / 2) * scale;
  floorCamera = { scale, ox, oy };

  fctx.save();
  fctx.translate(ox, oy);
  fctx.scale(scale, scale);

  drawRoomArchitecture(fctx);

  // Depth-sorted entities
  const items = [];
  layout.cornerPlants.forEach((p) => items.push({ y: p.pos.y, draw: () => drawSprite(fctx, `${p.id}_${p.ang}`, p.pos.x, p.pos.y, p.scale) }));
  layout.pediCaddies.forEach((p) => items.push({ y: p.y, draw: () => drawSprite(fctx, 'pedicure_side_caddy_SW', p.x, p.y, 1) }));

  // Pedicure stations
  layout.pediStations.forEach((slot) => {
    const busyTech = demo.techs.find((t) => t.state === 'busy' && t.station?.type === 'pedicure' && t.station?.index === slot.index);
    items.push({
      y: slot.pos.y,
      draw: () => {
        drawSprite(fctx, 'pedicure_platform_module_SW', slot.pos.x, slot.pos.y + 12.5, 1);
        drawSprite(fctx, 'pedicure_chair_basin_SW', slot.pos.x, slot.pos.y, 1);
        if (busyTech) {
          drawCharFrame(fctx, 'clients', 'client_f_01', 'seated_pedi', 'SW', slot.pos.x - 3, slot.pos.y - 2, elapsed);
        }
        const techPos = { x: slot.pos.x - 94.5, y: slot.pos.y + 47 };
        drawSprite(fctx, 'pedicure_tech_stool_SW', techPos.x - 11.5, techPos.y + 5.5, 1);
        if (busyTech) {
          drawCharFrame(fctx, 'techs', busyTech.presetId, 'seated_work', 'NE', techPos.x, techPos.y, elapsed);
        }
      },
    });
  });

  // Nail desk stations
  layout.nailStations.forEach((slot) => {
    const busyTech = demo.techs.find((t) => t.state === 'busy' && t.station?.type === 'nailDesk' && t.station?.index === slot.index);
    items.push({
      y: slot.pos.y,
      draw: () => {
        const techPos = { x: slot.pos.x + 37.5, y: slot.pos.y - 24.5 };
        const clientPos = { x: slot.pos.x - 43.5, y: slot.pos.y + 11.5 };
        drawSprite(fctx, 'nail_tech_stool_SW', techPos.x + 13, techPos.y - 1, 1);
        drawSprite(fctx, 'nail_desk_unit_SW', slot.pos.x, slot.pos.y, 1);
        if (busyTech) {
          drawCharFrame(fctx, 'techs', busyTech.presetId, 'seated_work', 'SW', techPos.x, techPos.y, elapsed);
        }
        drawSprite(fctx, 'nail_client_chair_NE', clientPos.x - 7.5, clientPos.y + 14, 1);
        if (busyTech) {
          drawCharFrame(fctx, 'clients', 'client_m_01', 'seated_nail', 'NE', clientPos.x, clientPos.y, elapsed);
        }
      },
    });
  });

  // Waiting chairs
  layout.waitingChairs.forEach((slot, idx) => {
    items.push({
      y: slot.pos.y,
      draw: () => {
        drawSprite(fctx, 'waiting_massage_chair_SW', slot.pos.x, slot.pos.y, 1);
        if (idx < demo.waitingClients.length) {
          drawCharFrame(fctx, 'clients', demo.waitingClients[idx], 'seated_waiting', 'SW', slot.pos.x - 5.5, slot.pos.y + 0.5, elapsed);
        }
      },
    });
  });

  // Reception Desk + Props
  items.push({
    y: layout.receptionPos.y,
    draw: () => {
      const ds = 1.21;
      drawSprite(fctx, 'reception_desk_SW', layout.receptionPos.x, layout.receptionPos.y, ds);
      drawSprite(fctx, 'reception_flower_vase_SE', layout.receptionPos.x + 22 * ds, layout.receptionPos.y - 70 * ds, 0.88 * ds);
      drawSprite(fctx, 'reception_pos_tablet_SW', layout.receptionPos.x - 26 * ds, layout.receptionPos.y - 66 * ds, 0.90 * ds);
    },
  });

  // Ông Địa Altar
  if (floorConfig.altar !== 'none') {
    const altarKey = `altar_ong_dia_${floorConfig.altar}_SW`;
    items.push({
      y: layout.altarPos.y,
      draw: () => drawSprite(fctx, altarKey, layout.altarPos.x, layout.altarPos.y, 1.15, true),
    });
  }

  // Corner Water Fountain
  if (floorConfig.fountain !== 'none') {
    items.push({
      y: layout.fountainPos.y,
      draw: () => drawFountain(fctx, layout.fountainPos, elapsed),
    });
  }

  // Aquarium
  items.push({
    y: layout.aquariumPos.y,
    draw: () => drawAquarium(fctx, layout.aquariumPos, elapsed),
  });

  // Free-roaming Idle Technicians
  demo.techs.filter((t) => t.clockedIn && t.state === 'idle').forEach((tech) => {
    const ag = agents.get(tech.id);
    if (!ag) return;
    items.push({
      y: ag.pos.y,
      draw: () => {
        fctx.fillStyle = 'rgba(74, 53, 40, 0.16)';
        fctx.beginPath();
        fctx.ellipse(ag.pos.x, ag.pos.y + 2, 18, 7, 0, 0, Math.PI * 2);
        fctx.fill();
        const tap = tapReactionMap.get(tech.id);
        const fps = ag.anim === 'walk' ? 6 : 12;
        const animElapsed = tap ? Math.max(0, elapsed - tap.start) : elapsed;
        drawCharFrame(fctx, 'techs', tech.presetId, ag.anim, ag.facing, ag.pos.x, ag.pos.y, animElapsed, fps, !tap);
      },
    });
  });

  items.sort((a, b) => a.y - b.y);
  for (const it of items) it.draw();

  // Floating hearts from air-kisses
  for (let i = floatingHearts.length - 1; i >= 0; i--) {
    const h = floatingHearts[i];
    const age = elapsed - h.start;
    if (age > h.dur || age < 0) { floatingHearts.splice(i, 1); continue; }
    const p = age / h.dur;
    const hy = h.y - p * 46;
    const hx = h.x + Math.sin(p * 6) * 6;
    const alpha = p < 0.2 ? p / 0.2 : Math.max(0, 1 - (p - 0.35) / 0.65);
    fctx.save();
    fctx.translate(hx, hy);
    fctx.scale(0.9 + p * 0.25, 0.9 + p * 0.25);
    fctx.fillStyle = `rgba(232, 118, 108, ${alpha.toFixed(2)})`;
    fctx.beginPath();
    fctx.moveTo(0, 6);
    fctx.bezierCurveTo(-10, -2, -10, -10, 0, -4);
    fctx.bezierCurveTo(10, -10, 10, -2, 0, 6);
    fctx.fill();
    fctx.restore();
  }

  fctx.restore();
}

// Canvas Click Interactions (disabled cleanly in Static mode)
let toastTimer = null;
function showFloorToast(msg) {
  const el = document.getElementById('demo-floor-toast');
  if (!el) return;
  el.textContent = msg;
  el.classList.add('is-visible');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el.classList.remove('is-visible'), 2200);
}

if (floorCanvas) {
  floorCanvas.addEventListener('click', (e) => {
    if (floorConfig.mode !== 'live') return;
    const rect = floorCanvas.getBoundingClientRect();
    const wx = (e.clientX - rect.left - floorCamera.ox) / floorCamera.scale;
    const wy = (e.clientY - rect.top - floorCamera.oy) / floorCamera.scale;

    // 1. Wall sconces
    for (const sc of getSconces()) {
      if (Math.abs(wx - sc.pos.x) < 38 && wy > sc.pos.y - 54 && wy < sc.pos.y + 34) {
        if (floorConfig.turnedOffSconces.has(sc.id)) floorConfig.turnedOffSconces.delete(sc.id);
        else floorConfig.turnedOffSconces.add(sc.id);
        return;
      }
    }

    // 2. Idle technicians
    for (const tech of demo.techs.filter((t) => t.clockedIn && t.state === 'idle')) {
      const ag = agents.get(tech.id);
      if (!ag) continue;
      if (Math.abs(wx - ag.pos.x) < 42 && wy > ag.pos.y - 140 && wy < ag.pos.y + 18) {
        const anim = Math.random() < 0.5 ? 'wave' : 'air_kiss';
        tapReactionMap.set(tech.id, { anim, start: simElapsed, end: simElapsed + 1.0 });
        if (anim === 'air_kiss') {
          floatingHearts.push({ x: ag.pos.x, y: ag.pos.y - 98, start: simElapsed, dur: 1.9 });
        }
        return;
      }
    }

    // 3. Aquarium feeding (7 feedings / hour cap)
    const aq = layout.aquariumPos;
    if (wx > aq.x - 120 && wx < aq.x + 190 && wy > aq.y - 280 && wy < aq.y + 20) {
      const now = Date.now();
      aquarium.feedTimestamps = aquarium.feedTimestamps.filter((ts) => now - ts < 3600000);
      if (aquarium.feedTimestamps.length < 7) {
        aquarium.feedTimestamps.push(now);
        for (let k = 0; k < 5; k++) {
          aquarium.pellets.push({ x: 0.2 + Math.random() * 0.6, y: 0.14 + Math.random() * 0.1, v: 0.3 + Math.random() * 0.4 });
        }
        showFloorToast(t('toast.fed', { left: 7 - aquarium.feedTimestamps.length }));
      } else {
        showFloorToast(t('toast.full'));
      }
    }
  });
}

// ============================================================
// 5. Roster Rendering & Interactive Modals
// ============================================================
function sortedIdle() {
  return demo.techs
    .filter((t) => t.clockedIn && t.state === 'idle')
    .sort((a, b) => a.ptsTenths - b.ptsTenths || a.idleSince - b.idleSince);
}

function allocateStation(type) {
  const order = type === 'pedicure' ? ['pedicure', 'nailDesk'] : ['nailDesk', 'pedicure'];
  for (const kind of order) {
    const occupied = new Set(
      demo.techs.filter((t) => t.state === 'busy' && t.station?.type === kind).map((t) => t.station.index)
    );
    const max = kind === 'pedicure' ? layout.pediStations.length : layout.nailStations.length;
    for (let i = 0; i < max; i++) {
      if (!occupied.has(i)) return { type: kind, index: i };
    }
  }
  return { type, index: 0 };
}

function logEvent(key, params = {}) {
  demo.latestEvent = { key, params };
}

function highlightTech(id) {
  demo.highlightId = id;
  renderRoster();
  setTimeout(() => {
    if (demo.highlightId === id) {
      demo.highlightId = null;
      renderRoster();
    }
  }, 2400);
}

function renderRoster() {
  const idle = sortedIdle();
  const busy = demo.techs.filter((t) => t.clockedIn && t.state === 'busy');
  const onBreak = demo.techs.filter((t) => t.clockedIn && t.state === 'break');

  document.getElementById('stat-served').textContent = t('stat.served', { n: demo.servedCount });
  document.getElementById('stat-busy').textContent = t('stat.busy', { n: busy.length });
  document.getElementById('stat-idle').textContent = t('stat.idle', { n: idle.length });
  document.getElementById('stat-late').textContent = t('stat.late', { n: 0 });
  const upNextEl = document.getElementById('stat-upnext');
  if (upNextEl) {
    upNextEl.textContent = idle.length
      ? t('stat.upnext', { name: idle[0].name })
      : t('stat.everyone_busy');
  }
  const latestEventEl = document.getElementById('demo-latest-event');
  if (latestEventEl) {
    const evParams = { ...demo.latestEvent.params };
    if (evParams.serviceObj) evParams.service = svcName(evParams.serviceObj);
    latestEventEl.textContent = t(demo.latestEvent.key, evParams);
  }

  const list = document.getElementById('demo-roster-list');
  if (!list) return;
  const ptsUnit = t('demo.unit.pts');
  const html = [];

  if (idle.length) {
    html.push(`<div class="roster-group-divider">${t('demo.group.available')}</div>`);
    idle.forEach((tech, idx) => {
      const up = idx === 0;
      const cls = `roster-card${up ? ' is-upnext' : ''}${demo.highlightId === tech.id ? ' is-highlighted' : ''}`;
      html.push(`
        <div class="${cls}">
          <div class="roster-card-top">
            <div class="roster-avatar"><img src="assets/sprites/avatars/${tech.presetId}.png" alt="${tech.name}"></div>
            <div class="roster-meta">
              <span class="roster-name">${tech.name}</span>
              <span class="roster-sub">${fmtTenths(tech.ptsTenths)} ${ptsUnit}</span>
            </div>
            <div class="roster-trailing">
              ${up ? `<span class="stat-pill stat-upnext">${t('demo.up_next')}</span>` : ''}
              <button type="button" class="card-btn" data-action="break" data-id="${tech.id}">${t('demo.action.break')}</button>
            </div>
          </div>
        </div>
      `);
    });
  }

  if (busy.length) {
    html.push(`<div class="roster-group-divider">${t('demo.group.busy')}</div>`);
    busy.forEach((tech) => {
      const cls = `roster-card is-busy${demo.highlightId === tech.id ? ' is-highlighted' : ''}`;
      html.push(`
        <div class="${cls}">
          <div class="roster-card-top">
            <div class="roster-avatar"><img src="assets/sprites/avatars/${tech.presetId}.png" alt="${tech.name}"></div>
            <div class="roster-meta">
              <span class="roster-name">${tech.name}</span>
              <span class="roster-sub">${svcName(tech.service)} · ${fmtTenths(tech.ptsTenths)} ${ptsUnit}</span>
            </div>
          </div>
          <div class="busy-actions">
            <button type="button" class="card-btn" data-action="finish" data-id="${tech.id}">${t('demo.action.finish')}</button>
            <button type="button" class="card-btn" data-action="transfer" data-id="${tech.id}">${t('demo.action.transfer')}</button>
          </div>
        </div>
      `);
    });
  }

  if (onBreak.length) {
    html.push(`<div class="roster-group-divider">${t('demo.group.break')}</div>`);
    onBreak.forEach((tech) => {
      html.push(`
        <div class="roster-card is-break">
          <div class="roster-card-top">
            <div class="roster-avatar"><img src="assets/sprites/avatars/${tech.presetId}.png" alt="${tech.name}"></div>
            <div class="roster-meta">
              <span class="roster-name">${tech.name}</span>
              <span class="roster-sub">${t('demo.status.on_break')}</span>
            </div>
            <div class="roster-trailing">
              <button type="button" class="card-btn" data-action="return" data-id="${tech.id}">${t('demo.action.return')}</button>
            </div>
          </div>
        </div>
      `);
    });
  }

  list.innerHTML = html.join('');
}

// Modal helpers
const backdrop = document.getElementById('demo-modal-backdrop');
const modalTitle = document.getElementById('demo-modal-title');
const modalBody = document.getElementById('demo-modal-body');
const modalConfirm = document.getElementById('demo-modal-confirm');
const modalCancel = document.getElementById('demo-modal-cancel');
const modalSheet = backdrop?.querySelector('.modal-sheet');
let currentModalConfirm = null;
let lastFocusedBeforeModal = null;

function getModalFocusables() {
  if (!modalSheet) return [];
  return Array.from(
    modalSheet.querySelectorAll('button:not([hidden]):not(:disabled), [href], input:not(:disabled), select:not(:disabled), textarea:not(:disabled), [tabindex]:not([tabindex="-1"])')
  );
}

function openModal(title, renderFn, onConfirm, cancelLabelKey = 'common.cancel') {
  lastFocusedBeforeModal = document.activeElement instanceof HTMLElement ? document.activeElement : null;
  modalTitle.textContent = title;
  currentModalConfirm = onConfirm;
  modalConfirm.hidden = !onConfirm;
  modalCancel.textContent = t(cancelLabelKey);
  renderFn();
  backdrop.hidden = false;
  requestAnimationFrame(() => {
    const focusables = getModalFocusables();
    (focusables[0] || modalCancel)?.focus();
  });
}

function closeModal() {
  if (backdrop.hidden) return;
  backdrop.hidden = true;
  currentModalConfirm = null;
  lastFocusedBeforeModal?.focus?.();
  lastFocusedBeforeModal = null;
}

modalCancel.addEventListener('click', closeModal);
backdrop.addEventListener('click', (e) => { if (e.target === backdrop) closeModal(); });
modalConfirm.addEventListener('click', () => {
  if (currentModalConfirm) currentModalConfirm();
});

document.addEventListener('keydown', (e) => {
  if (backdrop.hidden) return;
  if (e.key === 'Escape') {
    e.preventDefault();
    closeModal();
    return;
  }
  if (e.key === 'Tab') {
    const focusables = getModalFocusables();
    if (!focusables.length) return;
    const first = focusables[0];
    const last = focusables[focusables.length - 1];
    if (e.shiftKey && document.activeElement === first) {
      e.preventDefault();
      last.focus();
    } else if (!e.shiftKey && document.activeElement === last) {
      e.preventDefault();
      first.focus();
    }
  }
});

function openAssignModal() {
  const eligible = sortedIdle();
  if (!eligible.length) {
    showFloorToast(t('stat.everyone_busy'));
    return;
  }
  let techId = eligible[0].id;
  let isAppt = false;
  let selectedSvcId = CATALOG[0].id;
  let useOverride = false;
  let deltaTenths = 0;

  const draw = () => {
    const svc = CATALOG.find((s) => s.id === selectedSvcId);
    const tech = demo.techs.find((x) => x.id === techId);
    const baseTenths = svc.price; // $10 = 1.0 pt -> price dollars == tenths!
    const adjusted = Math.max(0, baseTenths + (useOverride ? deltaTenths : 0));
    const finalTenths = isAppt ? Math.round(adjusted * 0.8) : adjusted;
    const ptsUnit = t('demo.unit.pts');
    const deltaStr = deltaTenths > 0 ? `+${fmtTenths(deltaTenths)} ${ptsUnit}` : deltaTenths < 0 ? `-${fmtTenths(-deltaTenths)} ${ptsUnit}` : `0.0 ${ptsUnit}`;

    modalBody.innerHTML = `
      <div class="modal-card">
        <div class="seg-control">
          <button type="button" class="seg-btn ${!isAppt ? 'is-active' : ''}" id="m-walkin">${t('modal.assign.walkin')}</button>
          <button type="button" class="seg-btn ${isAppt ? 'is-active' : ''}" id="m-appt">${t('modal.assign.appt')}</button>
        </div>
        ${isAppt ? `<p class="preview-caption" style="color:var(--sage-teal-deep)">${t('modal.assign.appt_note')}</p>` : ''}
        <div class="modal-row">
          <span>${t('modal.assign.to')}</span>
          <select id="m-tech">
            ${eligible.map((x) => `<option value="${x.id}" ${x.id === techId ? 'selected' : ''}>${x.name} (${fmtTenths(x.ptsTenths)} ${ptsUnit})</option>`).join('')}
          </select>
        </div>
      </div>

      <div>
        <div class="modal-section-label">${t('modal.assign.services')}</div>
        <div class="modal-card" style="gap:0;padding:4px 12px;">
          ${CATALOG.map((s) => `
            <button type="button" class="service-option ${s.id === selectedSvcId ? 'is-selected' : ''}" data-svc="${s.id}">
              <span class="service-check">
                <span class="service-dot">${s.id === selectedSvcId ? '✓' : ''}</span>
                <span>${svcName(s)}</span>
              </span>
              <span style="color:var(--espresso-secondary);font-variant-numeric:tabular-nums;">$${s.price}</span>
            </button>
          `).join('')}
        </div>
      </div>

      <div>
        <div class="modal-section-label">${t('modal.assign.override_section')}</div>
        <div class="modal-card">
          <label class="modal-row" style="cursor:pointer;">
            <span>${t('modal.assign.override_toggle')}</span>
            <input type="checkbox" id="m-override" ${useOverride ? 'checked' : ''} style="width:18px;height:18px;accent-color:var(--sage-teal-deep)">
          </label>
          ${useOverride ? `
            <div class="delta-stepper">
              <button type="button" class="delta-btn" id="m-delta-minus">−</button>
              <span class="delta-val">${deltaStr}</span>
              <button type="button" class="delta-btn" id="m-delta-plus">+</button>
            </div>
            <p class="preview-caption">${t('modal.assign.override_preview', { name: tech.name, final: fmtTenths(finalTenths), base: fmtTenths(baseTenths) })}</p>
          ` : ''}
        </div>
      </div>
    `;

    modalBody.querySelector('#m-walkin').onclick = () => { isAppt = false; draw(); };
    modalBody.querySelector('#m-appt').onclick = () => { isAppt = true; draw(); };
    modalBody.querySelector('#m-tech').onchange = (e) => { techId = e.target.value; draw(); };
    modalBody.querySelectorAll('[data-svc]').forEach((b) => {
      b.onclick = () => { selectedSvcId = b.dataset.svc; deltaTenths = 0; draw(); };
    });
    modalBody.querySelector('#m-override').onchange = (e) => { useOverride = e.target.checked; if (!useOverride) deltaTenths = 0; draw(); };
    const minus = modalBody.querySelector('#m-delta-minus');
    const plus = modalBody.querySelector('#m-delta-plus');
    if (minus) minus.onclick = () => { if (baseTenths + deltaTenths > 0) { deltaTenths--; draw(); } };
    if (plus) plus.onclick = () => { if (baseTenths + deltaTenths < 200) { deltaTenths++; draw(); } };
  };

  openModal(t('demo.btn.assign'), draw, () => {
    const svc = CATALOG.find((s) => s.id === selectedSvcId);
    const tech = demo.techs.find((x) => x.id === techId);
    const baseTenths = svc.price;
    const adjusted = Math.max(0, baseTenths + (useOverride ? deltaTenths : 0));
    const finalTenths = isAppt ? Math.round(adjusted * 0.8) : adjusted;
    tech.state = 'busy';
    tech.station = allocateStation(svc.station);
    tech.service = { name: svc.name, nameVi: svc.nameVi, price: svc.price, tenths: finalTenths };
    logEvent('event.started', { tech: tech.name, serviceObj: tech.service });
    closeModal();
    highlightTech(tech.id);
    requestSingleFloorRender();
  });
}

function openTransferModal(sourceId) {
  const source = demo.techs.find((x) => x.id === sourceId);
  const recipients = demo.techs.filter((x) => x.clockedIn && x.id !== sourceId && x.state === 'idle');
  if (!source || !recipients.length) {
    showFloorToast(t('stat.everyone_busy'));
    return;
  }
  let targetId = recipients[0].id;
  let keptDollars = 0;
  const totalDollars = source.service.price;

  const draw = () => {
    const target = demo.techs.find((x) => x.id === targetId);
    const ptsUnit = t('demo.unit.pts');
    modalBody.innerHTML = `
      <div class="modal-card">
        <div class="modal-row">
          <span>${t('modal.transfer.recipient')}</span>
          <select id="tr-target">
            ${recipients.map((r) => `<option value="${r.id}" ${r.id === targetId ? 'selected' : ''}>${r.name} (${fmtTenths(r.ptsTenths)} ${ptsUnit})</option>`).join('')}
          </select>
        </div>
      </div>
      <div>
        <div class="modal-section-label">${t('modal.transfer.split')}</div>
        <div class="modal-card">
          <strong style="font-size:0.92rem">${svcName(source.service)} ($${totalDollars})</strong>
          <input type="range" class="split-slider" id="tr-slider" min="0" max="${totalDollars}" step="1" value="${keptDollars}">
          <p class="preview-caption" id="tr-summary">${t('modal.transfer.summary', { source: source.name, kept: keptDollars, recipient: target.name, transferred: totalDollars - keptDollars })}</p>
        </div>
      </div>
    `;
    modalBody.querySelector('#tr-target').onchange = (e) => { targetId = e.target.value; draw(); };
    modalBody.querySelector('#tr-slider').oninput = (e) => {
      keptDollars = Number(e.target.value);
      const tgt = demo.techs.find((x) => x.id === targetId);
      modalBody.querySelector('#tr-summary').textContent = t('modal.transfer.summary', {
        source: source.name, kept: keptDollars, recipient: tgt.name, transferred: totalDollars - keptDollars,
      });
    };
  };

  openModal(t('modal.transfer.title'), draw, () => {
    const target = demo.techs.find((x) => x.id === targetId);
    const svc = source.service;
    const keptTenths = Math.round((svc.tenths * keptDollars) / Math.max(1, totalDollars));
    const gotTenths = Math.max(0, svc.tenths - keptTenths);

    source.ptsTenths += keptTenths;
    source.state = 'idle';
    source.idleSince = ++demo.clockSeq;
    const st = source.station;
    source.station = null;
    source.service = null;

    target.state = 'busy';
    target.station = st;
    target.service = { name: svc.name, nameVi: svc.nameVi, price: totalDollars - keptDollars, tenths: gotTenths };
    logEvent('event.transfer', { source: source.name, target: target.name, serviceObj: svc, kept: keptDollars, got: totalDollars - keptDollars });
    closeModal();
    highlightTech(target.id);
    requestSingleFloorRender();
  });
}

function openClockInModal() {
  const offClock = demo.techs.filter((x) => !x.clockedIn);
  openModal(t('modal.clockin.title'), () => {
    if (!offClock.length) {
      modalBody.innerHTML = `<div class="modal-card"><p class="preview-caption" style="color:var(--espresso-secondary)">${t('modal.clockin.all_in')}</p></div>`;
    } else {
      modalBody.innerHTML = `<div class="modal-card">${offClock.map((x) => `<button type="button" class="service-option" data-ci="${x.id}"><span>${x.name}</span><span>${t('demo.btn.clockin')}</span></button>`).join('')}</div>`;
      modalBody.querySelectorAll('[data-ci]').forEach((b) => {
        b.onclick = () => {
          const tech = demo.techs.find((x) => x.id === b.dataset.ci);
          tech.clockedIn = true; tech.state = 'idle'; tech.idleSince = ++demo.clockSeq;
          logEvent('event.clockin', { tech: tech.name });
          closeModal();
          highlightTech(tech.id);
          requestSingleFloorRender();
        };
      });
    }
  }, null);
}

// Roster action click delegation
document.getElementById('demo-roster-list')?.addEventListener('click', (e) => {
  const btn = e.target.closest('button[data-action]');
  if (!btn) return;
  const tech = demo.techs.find((x) => x.id === btn.dataset.id);
  if (!tech) return;
  const act = btn.dataset.action;
  if (act === 'break') {
    tech.state = 'break';
    logEvent('event.break', { tech: tech.name });
    renderRoster();
    requestSingleFloorRender();
  } else if (act === 'return') {
    tech.state = 'idle';
    tech.idleSince = ++demo.clockSeq;
    logEvent('event.return', { tech: tech.name });
    highlightTech(tech.id);
    requestSingleFloorRender();
  } else if (act === 'finish') {
    const svc = tech.service;
    tech.ptsTenths += svc.tenths;
    tech.state = 'idle';
    tech.station = null;
    tech.service = null;
    tech.idleSince = ++demo.clockSeq;
    demo.servedCount++;
    logEvent('event.finished', { tech: tech.name, serviceObj: svc, pts: fmtTenths(svc.tenths) });
    highlightTech(tech.id);
    requestSingleFloorRender();
  } else if (act === 'transfer') {
    openTransferModal(tech.id);
  }
});

document.getElementById('demo-open-assign')?.addEventListener('click', openAssignModal);
document.getElementById('demo-open-clockin')?.addEventListener('click', openClockInModal);
document.getElementById('demo-reset-btn')?.addEventListener('click', () => {
  demo = createInitialState();
  agents.clear();
  ambientMap.clear();
  tapReactionMap.clear();
  cooldowns.clear();
  floatingHearts.length = 0;
  aquarium.pellets.length = 0;
  aquarium.feedTimestamps.length = 0;
  const baseScales = [0.27, 0.29, 0.26, 0.25, 0.24];
  aquarium.fishes.forEach((f, idx) => { f.scale = baseScales[idx] || 0.26; });
  floorConfig.tile = 'travertine_sand';
  floorConfig.slats = 'sage_green';
  floorConfig.altar = 'honey_oak';
  floorConfig.fountain = 'zen_bamboo';
  floorConfig.turnedOffSconces.clear();
  const tileSel = document.getElementById('demo-floor-tile');
  const slatSel = document.getElementById('demo-wall-slats');
  const altarSel = document.getElementById('demo-altar');
  const ftnSel = document.getElementById('demo-fountain');
  if (tileSel) tileSel.value = floorConfig.tile;
  if (slatSel) slatSel.value = floorConfig.slats;
  if (altarSel) altarSel.value = floorConfig.altar;
  if (ftnSel) ftnSel.value = floorConfig.fountain;
  stepSimulation(simElapsed, 0.01);
  renderRoster();
  requestSingleFloorRender();
});

// Customization dropdowns & Live/Static pills
document.getElementById('demo-floor-tile')?.addEventListener('change', (e) => {
  floorConfig.tile = e.target.value;
  requestSingleFloorRender();
});
document.getElementById('demo-wall-slats')?.addEventListener('change', (e) => {
  floorConfig.slats = e.target.value;
  requestSingleFloorRender();
});
document.getElementById('demo-altar')?.addEventListener('change', (e) => {
  floorConfig.altar = e.target.value;
  requestSingleFloorRender();
});
document.getElementById('demo-fountain')?.addEventListener('change', (e) => {
  floorConfig.fountain = e.target.value;
  requestSingleFloorRender();
});

document.querySelectorAll('[data-floor-mode]').forEach((btn) => {
  btn.addEventListener('click', () => {
    floorConfig.mode = btn.dataset.floorMode;
    document.querySelectorAll('[data-floor-mode]').forEach((b) => b.classList.toggle('is-active', b === btn));
    syncFloorLoop();
  });
});

// Mobile Menu Toggle (combines Live Demo, How It Works, and Language Switcher on <= 680px)
const mobileMenuBtn = document.getElementById('mobile-menu-btn');
const mobileMenuPanel = document.getElementById('mobile-menu-panel');

function closeMobileMenu() {
  if (!mobileMenuBtn || !mobileMenuPanel) return;
  mobileMenuBtn.setAttribute('aria-expanded', 'false');
  mobileMenuPanel.hidden = true;
}

mobileMenuBtn?.addEventListener('click', () => {
  if (!mobileMenuPanel) return;
  const open = mobileMenuPanel.hidden;
  mobileMenuPanel.hidden = !open;
  mobileMenuBtn.setAttribute('aria-expanded', open ? 'true' : 'false');
});

mobileMenuPanel?.querySelectorAll('a[href^="#"]').forEach((link) => {
  link.addEventListener('click', closeMobileMenu);
});

document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape') closeMobileMenu();
});

document.addEventListener('click', (e) => {
  if (mobileMenuPanel && !mobileMenuPanel.hidden && !e.target.closest('.site-header')) {
    closeMobileMenu();
  }
});

// Graceful Smooth Scroll for All Section Anchor Links
let scrollAnimId = null;

function smoothScrollToY(targetY, duration = 760) {
  if (scrollAnimId) cancelAnimationFrame(scrollAnimId);
  const startY = window.scrollY || window.pageYOffset || 0;
  const maxY = Math.max(0, document.documentElement.scrollHeight - window.innerHeight);
  const clampedTarget = Math.max(0, Math.min(maxY, targetY));
  const diff = clampedTarget - startY;
  if (Math.abs(diff) < 2) return;

  const startTime = performance.now();
  const easeInOutCubic = (t) => (t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2);

  function step(now) {
    const p = Math.min(1, (now - startTime) / duration);
    window.scrollTo(0, startY + diff * easeInOutCubic(p));
    if (p < 1) {
      scrollAnimId = requestAnimationFrame(step);
    } else {
      scrollAnimId = null;
    }
  }
  scrollAnimId = requestAnimationFrame(step);
}

document.querySelectorAll('a[href^="#"]').forEach((anchor) => {
  const href = anchor.getAttribute('href');
  if (!href || href === '#' || href === '#app-store-soon') return;
  const target = document.querySelector(href);
  if (!target) return;

  anchor.addEventListener('click', (e) => {
    e.preventDefault();
    const headerH = document.querySelector('.site-header')?.offsetHeight || 66;
    const targetTop = href === '#top'
      ? 0
      : target.getBoundingClientRect().top + (window.scrollY || window.pageYOffset || 0) - headerH - 8;
    const dist = Math.abs(targetTop - (window.scrollY || 0));
    const duration = Math.max(580, Math.min(960, 460 + dist * 0.18));
    smoothScrollToY(targetTop, duration);
    if (history.pushState) history.pushState(null, '', href);
  });
});

// App Store placeholder toast
let pageToastTimer = null;
document.querySelectorAll('a[href="#app-store-soon"], a[href="#download"].plan-btn').forEach((link) => {
  link.addEventListener('click', (e) => {
    if (link.getAttribute('href') === '#app-store-soon') {
      e.preventDefault();
      const pt = document.getElementById('page-toast');
      if (!pt) return;
      pt.textContent = t('toast.appstore');
      pt.classList.add('is-visible');
      clearTimeout(pageToastTimer);
      pageToastTimer = setTimeout(() => pt.classList.remove('is-visible'), 3000);
    }
  });
});

// 3D Double-Sided Proof Flip Card + Synced Editorial Copy
const copyFront = document.querySelector('[data-copy-side="front"]');
const copyBack = document.querySelector('[data-copy-side="back"]');

window.addEventListener('fairq:flip', (e) => {
  const flipped = Boolean(e.detail?.flipped);
  if (copyFront && copyBack) {
    copyFront.classList.toggle('is-active', !flipped);
    copyFront.setAttribute('aria-hidden', flipped ? 'true' : 'false');
    copyBack.classList.toggle('is-active', flipped);
    copyBack.setAttribute('aria-hidden', flipped ? 'false' : 'true');
  }
});

// FAQ Accordion
document.querySelectorAll('.faq-trigger').forEach((btn) => {
  btn.addEventListener('click', () => {
    const item = btn.closest('.faq-item');
    const panel = item?.querySelector('.faq-panel');
    if (!item || !panel) return;
    const willOpen = !item.classList.contains('is-open');

    document.querySelectorAll('.faq-item.is-open').forEach((other) => {
      if (other !== item) {
        other.classList.remove('is-open');
        other.querySelector('.faq-trigger')?.setAttribute('aria-expanded', 'false');
        const op = other.querySelector('.faq-panel');
        if (op) op.hidden = true;
      }
    });

    item.classList.toggle('is-open', willOpen);
    btn.setAttribute('aria-expanded', willOpen ? 'true' : 'false');
    panel.hidden = !willOpen;
  });
});

// Privacy Statement Modal
document.getElementById('open-privacy-btn')?.addEventListener('click', () => {
  openModal(t('privacy.title'), () => {
    modalBody.innerHTML = `
      <div class="modal-card privacy-modal-content">
        <p>${t('privacy.intro')}</p>
        <h4>${t('privacy.h1')}</h4>
        <p>${t('privacy.p1')}</p>
        <h4>${t('privacy.h2')}</h4>
        <p>${t('privacy.p2')}</p>
        <h4>${t('privacy.h3')}</h4>
        <p>${t('privacy.p3')}</p>
        <h4>${t('privacy.h4')}</h4>
        <p>${t('privacy.p4')}</p>
      </div>
    `;
  }, null, 'common.close');
});

// Subtle Scroll Parallax Between Sections + CTA Banner Entrance/Fade Parallax
const parallaxEls = Array.from(document.querySelectorAll('[data-parallax]'));
const ctaSection = document.getElementById('get-fairq');
const ctaCard = ctaSection?.querySelector('.closing-cta-card');
const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
let parallaxTicking = false;

function updateParallax() {
  parallaxTicking = false;
  if (reducedMotion.matches) {
    parallaxEls.forEach((el) => { el.style.transform = ''; });
    if (ctaCard) {
      ctaCard.style.transform = '';
      ctaCard.style.opacity = '';
    }
    return;
  }

  const vh = window.innerHeight || 800;

  if (window.innerWidth > 900) {
    parallaxEls.forEach((el) => {
      const speed = parseFloat(el.dataset.parallax || '0');
      const rect = el.getBoundingClientRect();
      const centerOffset = (rect.top + rect.height / 2) - vh / 2;
      const shift = Math.max(-24, Math.min(24, centerOffset * speed));
      el.style.transform = `translate3d(0, ${shift.toFixed(1)}px, 0)`;
    });
  } else {
    parallaxEls.forEach((el) => { el.style.transform = ''; });
  }

  if (ctaSection && ctaCard) {
    const rect = ctaSection.getBoundingClientRect();
    const cardCenter = rect.top + rect.height / 2;
    const progress = (cardCenter - vh / 2) / (vh * 0.65); // +1 below, 0 centered, -1 above
    const clamped = Math.max(-1.2, Math.min(1.2, progress));

    let opacity = 1;
    if (clamped > 0.45) {
      opacity = Math.max(0.2, 1 - (clamped - 0.45) * 1.15);
    } else if (clamped < -0.45) {
      opacity = Math.max(0.15, 1 - (-clamped - 0.45) * 1.25);
    }

    const shiftY = clamped * 26;
    const scale = 1 - Math.min(0.035, Math.abs(clamped) * 0.025);
    ctaCard.style.opacity = opacity.toFixed(3);
    ctaCard.style.transform = `translate3d(0, ${shiftY.toFixed(1)}px, 0) scale(${scale.toFixed(4)})`;
  }
}

window.addEventListener('scroll', () => {
  if (!parallaxTicking) {
    parallaxTicking = true;
    requestAnimationFrame(updateParallax);
  }
}, { passive: true });
window.addEventListener('resize', () => { requestAnimationFrame(updateParallax); }, { passive: true });
updateParallax();

// Bilingual EN | Tiếng Việt live switcher
function applyLanguage(newLang) {
  lang = newLang === 'vi' ? 'vi' : 'en';
  document.documentElement.lang = lang;
  document.querySelectorAll('[data-i18n]').forEach((el) => {
    const key = el.getAttribute('data-i18n');
    const val = t(key);
    if (val) el.textContent = val;
  });
  document.querySelectorAll('.lang-btn').forEach((b) => {
    const active = b.dataset.lang === lang;
    b.classList.toggle('is-active', active);
    b.setAttribute('aria-pressed', active ? 'true' : 'false');
  });
  renderRoster();
  updateShowcaseCaption();
  window.dispatchEvent(new CustomEvent('fairq:langchange', { detail: { lang } }));
}

// ============================================================
// 6. 5-Configuration Salon Floor Showcase Carousel
// ============================================================
const SHOWCASE_SLIDES = [
  {
    titleKey: 'showcase.slide1.title',
    tile: 'oak_plank',
    slats: 'space_gray',
    fountain: 'zen_bamboo',
    altar: 'honey_oak',
    waiting: ['client_f_01'],
    busy: [
      { presetId: 'tech_f_02', station: { type: 'nailDesk', index: 0 } },
      { presetId: 'tech_f_03', station: { type: 'pedicure', index: 0 } },
    ],
    roam: [
      { presetId: 'tech_m_01', tx: 5.8, ty: 3.3, anim: 'walk', facing: 'SE' },
      { presetId: 'tech_f_01', tx: 9.5, ty: 4.5, anim: 'air_kiss', facing: 'SW' },
    ],
    offSconces: [],
    techCount: 4,
  },
  {
    titleKey: 'showcase.slide2.title',
    tile: 'cream_marble',
    slats: 'sage_green',
    fountain: 'lotus_ceramic',
    altar: 'rosewood',
    waiting: ['client_f_01', 'client_m_01'],
    busy: [
      { presetId: 'tech_f_01', station: { type: 'nailDesk', index: 0 } },
      { presetId: 'tech_m_02', station: { type: 'nailDesk', index: 1 } },
      { presetId: 'tech_f_03', station: { type: 'pedicure', index: 0 } },
    ],
    roam: [
      { presetId: 'tech_m_01', tx: 4.4, ty: 3.2, anim: 'wave', facing: 'SE' },
      { presetId: 'tech_f_02', tx: 9.6, ty: 3.8, anim: 'walk', facing: 'SW' },
    ],
    offSconces: [],
    techCount: 5,
  },
  {
    titleKey: 'showcase.slide3.title',
    tile: 'blush_checker',
    slats: 'warm_beige',
    fountain: 'terracotta_urn',
    altar: 'cream_walnut',
    waiting: ['client_m_01'],
    busy: [
      { presetId: 'tech_f_02', station: { type: 'nailDesk', index: 1 } },
      { presetId: 'tech_m_03', station: { type: 'pedicure', index: 1 } },
    ],
    roam: [
      { presetId: 'tech_f_01', tx: 3.6, ty: 3.3, anim: 'idle', facing: 'SE' },
    ],
    offSconces: ['r1'],
    techCount: 3,
  },
  {
    titleKey: 'showcase.slide4.title',
    tile: 'slate_porcelain',
    slats: 'warm_oak',
    fountain: 'zen_bamboo',
    altar: 'rosewood',
    waiting: ['client_f_01', 'client_m_01'],
    busy: [
      { presetId: 'tech_m_01', station: { type: 'nailDesk', index: 0 } },
      { presetId: 'tech_f_02', station: { type: 'nailDesk', index: 1 } },
      { presetId: 'tech_f_03', station: { type: 'pedicure', index: 0 } },
      { presetId: 'tech_m_02', station: { type: 'pedicure', index: 1 } },
    ],
    roam: [
      { presetId: 'tech_f_01', tx: 5.8, ty: 6.4, anim: 'walk', facing: 'NE' },
      { presetId: 'tech_m_03', tx: 9.6, ty: 6.9, anim: 'wave', facing: 'NW' },
    ],
    offSconces: [],
    techCount: 6,
  },
  {
    titleKey: 'showcase.slide5.title',
    tile: 'travertine_sand',
    slats: 'warm_beige',
    fountain: 'lotus_ceramic',
    altar: 'honey_oak',
    waiting: ['client_f_01'],
    busy: [
      { presetId: 'tech_m_02', station: { type: 'nailDesk', index: 0 } },
      { presetId: 'tech_f_01', station: { type: 'pedicure', index: 0 } },
      { presetId: 'tech_f_03', station: { type: 'pedicure', index: 1 } },
    ],
    roam: [
      { presetId: 'tech_m_01', tx: 9.5, ty: 4.5, anim: 'wave', facing: 'SW' },
    ],
    offSconces: [],
    techCount: 4,
  },
];

let showcaseIndex = 0;

function updateShowcaseCaption() {
  const slide = SHOWCASE_SLIDES[showcaseIndex];
  const nameEl = document.getElementById('showcase-name');
  const metaEl = document.getElementById('showcase-meta');
  if (!slide || !nameEl || !metaEl) return;
  nameEl.textContent = t(slide.titleKey);
  metaEl.textContent = [
    t(`tile.${slide.tile}`),
    t(`slat.${slide.slats}`),
    t(`fountain.${slide.fountain}`),
    t(`altar.${slide.altar}`),
    t('showcase.techs', { n: slide.techCount }),
  ].join(' · ');
}

function setShowcaseSlide(idx) {
  showcaseIndex = (idx + SHOWCASE_SLIDES.length) % SHOWCASE_SLIDES.length;
  const track = document.getElementById('showcase-track');
  if (track) track.style.transform = `translateX(-${showcaseIndex * 100}%)`;
  document.querySelectorAll('.showcase-dot').forEach((d, i) => {
    const active = i === showcaseIndex;
    d.classList.toggle('is-active', active);
    d.setAttribute('aria-selected', active ? 'true' : 'false');
  });
  updateShowcaseCaption();
}

function renderShowcaseSnapshot(slide, idx) {
  const cw = 1320;
  const ch = 810;
  const off = document.createElement('canvas');
  off.width = cw;
  off.height = ch;
  const ctx = off.getContext('2d');

  const savedCfg = {
    tile: floorConfig.tile,
    slats: floorConfig.slats,
    altar: floorConfig.altar,
    fountain: floorConfig.fountain,
    off: new Set(floorConfig.turnedOffSconces),
  };

  try {
    floorConfig.tile = slide.tile;
    floorConfig.slats = slide.slats;
    floorConfig.altar = slide.altar;
    floorConfig.fountain = slide.fountain;
    floorConfig.turnedOffSconces = new Set(slide.offSconces);

    ctx.fillStyle = '#FAF3E8';
    ctx.fillRect(0, 0, cw, ch);

    const b = layout.bounds;
    const scale = Math.min((cw - 24) / (b.maxX - b.minX), (ch - 24) / (b.maxY - b.minY));
    const ox = cw / 2 - ((b.minX + b.maxX) / 2) * scale;
    const oy = ch / 2 - ((b.minY + b.maxY) / 2) * scale;

    ctx.save();
    ctx.translate(ox, oy);
    ctx.scale(scale, scale);

    drawRoomArchitecture(ctx);

    const elapsed = 1.4 + idx * 0.9;
    const items = [];
    layout.cornerPlants.forEach((p) => items.push({ y: p.pos.y, draw: () => drawSprite(ctx, `${p.id}_${p.ang}`, p.pos.x, p.pos.y, p.scale) }));
    layout.pediCaddies.forEach((p) => items.push({ y: p.y, draw: () => drawSprite(ctx, 'pedicure_side_caddy_SW', p.x, p.y, 1) }));

    layout.pediStations.forEach((slot) => {
      const busyTech = slide.busy.find((t) => t.station.type === 'pedicure' && t.station.index === slot.index);
      items.push({
        y: slot.pos.y,
        draw: () => {
          drawSprite(ctx, 'pedicure_platform_module_SW', slot.pos.x, slot.pos.y + 12.5, 1);
          drawSprite(ctx, 'pedicure_chair_basin_SW', slot.pos.x, slot.pos.y, 1);
          if (busyTech) drawCharFrame(ctx, 'clients', 'client_f_01', 'seated_pedi', 'SW', slot.pos.x - 3, slot.pos.y - 2, elapsed);
          const techPos = { x: slot.pos.x - 94.5, y: slot.pos.y + 47 };
          drawSprite(ctx, 'pedicure_tech_stool_SW', techPos.x - 11.5, techPos.y + 5.5, 1);
          if (busyTech) drawCharFrame(ctx, 'techs', busyTech.presetId, 'seated_work', 'NE', techPos.x, techPos.y, elapsed);
        },
      });
    });

    layout.nailStations.forEach((slot) => {
      const busyTech = slide.busy.find((t) => t.station.type === 'nailDesk' && t.station.index === slot.index);
      items.push({
        y: slot.pos.y,
        draw: () => {
          const techPos = { x: slot.pos.x + 37.5, y: slot.pos.y - 24.5 };
          const clientPos = { x: slot.pos.x - 43.5, y: slot.pos.y + 11.5 };
          drawSprite(ctx, 'nail_tech_stool_SW', techPos.x + 13, techPos.y - 1, 1);
          drawSprite(ctx, 'nail_desk_unit_SW', slot.pos.x, slot.pos.y, 1);
          if (busyTech) drawCharFrame(ctx, 'techs', busyTech.presetId, 'seated_work', 'SW', techPos.x, techPos.y, elapsed);
          drawSprite(ctx, 'nail_client_chair_NE', clientPos.x - 7.5, clientPos.y + 14, 1);
          if (busyTech) drawCharFrame(ctx, 'clients', 'client_m_01', 'seated_nail', 'NE', clientPos.x, clientPos.y, elapsed);
        },
      });
    });

    layout.waitingChairs.forEach((slot, cIdx) => {
      items.push({
        y: slot.pos.y,
        draw: () => {
          drawSprite(ctx, 'waiting_massage_chair_SW', slot.pos.x, slot.pos.y, 1);
          if (cIdx < slide.waiting.length) {
            drawCharFrame(ctx, 'clients', slide.waiting[cIdx], 'seated_waiting', 'SW', slot.pos.x - 5.5, slot.pos.y + 0.5, elapsed);
          }
        },
      });
    });

    items.push({
      y: layout.receptionPos.y,
      draw: () => {
        const ds = 1.21;
        drawSprite(ctx, 'reception_desk_SW', layout.receptionPos.x, layout.receptionPos.y, ds);
        drawSprite(ctx, 'reception_flower_vase_SE', layout.receptionPos.x + 22 * ds, layout.receptionPos.y - 70 * ds, 0.88 * ds);
        drawSprite(ctx, 'reception_pos_tablet_SW', layout.receptionPos.x - 26 * ds, layout.receptionPos.y - 66 * ds, 0.90 * ds);
      },
    });

    if (slide.altar !== 'none') {
      items.push({
        y: layout.altarPos.y,
        draw: () => drawSprite(ctx, `altar_ong_dia_${slide.altar}_SW`, layout.altarPos.x, layout.altarPos.y, 1.15, true),
      });
    }
    if (slide.fountain !== 'none') {
      items.push({ y: layout.fountainPos.y, draw: () => drawFountain(ctx, layout.fountainPos, elapsed) });
    }
    items.push({ y: layout.aquariumPos.y, draw: () => drawAquarium(ctx, layout.aquariumPos, elapsed) });

    slide.roam.forEach((r) => {
      const p = isoToScreen(r.tx, r.ty);
      items.push({
        y: p.y,
        draw: () => {
          ctx.fillStyle = 'rgba(74, 53, 40, 0.16)';
          ctx.beginPath();
          ctx.ellipse(p.x, p.y + 2, 18, 7, 0, 0, Math.PI * 2);
          ctx.fill();
          drawCharFrame(ctx, 'techs', r.presetId, r.anim, r.facing, p.x, p.y, elapsed, 8);
        },
      });
    });

    items.sort((a, b) => a.y - b.y);
    for (const it of items) it.draw();
    ctx.restore();
  } finally {
    floorConfig.tile = savedCfg.tile;
    floorConfig.slats = savedCfg.slats;
    floorConfig.altar = savedCfg.altar;
    floorConfig.fountain = savedCfg.fountain;
    floorConfig.turnedOffSconces = savedCfg.off;
  }

  const webp = off.toDataURL('image/webp', 0.90);
  return webp.startsWith('data:image/webp') ? webp : off.toDataURL('image/png');
}

function buildShowcaseCarouselShell() {
  const track = document.getElementById('showcase-track');
  const dots = document.getElementById('showcase-dots');
  if (!track || !dots) return;

  track.innerHTML = SHOWCASE_SLIDES.map((slide, idx) => (
    `<figure class="showcase-slide" data-slide-idx="${idx}"><img alt="${t(slide.titleKey)}" ${idx === 0 ? 'decoding="sync"' : 'decoding="async"'}></figure>`
  )).join('');

  dots.innerHTML = SHOWCASE_SLIDES.map((_, idx) => (
    `<button type="button" class="showcase-dot${idx === 0 ? ' is-active' : ''}" role="tab" aria-selected="${idx === 0 ? 'true' : 'false'}" data-slide="${idx}">${idx + 1}</button>`
  )).join('');

  let autoPlayTimer = null;
  let carouselVisible = true;
  let isHovering = false;

  function stopAutoPlay() {
    if (autoPlayTimer !== null) {
      clearInterval(autoPlayTimer);
      autoPlayTimer = null;
    }
  }

  function startAutoPlay() {
    stopAutoPlay();
    if (reducedMotion.matches || document.hidden || !carouselVisible || isHovering) return;
    autoPlayTimer = setInterval(() => {
      setShowcaseSlide(showcaseIndex + 1);
    }, 5000);
  }

  dots.querySelectorAll('.showcase-dot').forEach((btn) => {
    btn.addEventListener('click', () => {
      setShowcaseSlide(Number(btn.dataset.slide));
      startAutoPlay();
    });
  });

  const carousel = document.getElementById('showcase-carousel');
  let touchStartX = null;
  carousel?.addEventListener('touchstart', (e) => { touchStartX = e.touches[0].clientX; }, { passive: true });
  carousel?.addEventListener('touchend', (e) => {
    if (touchStartX === null) return;
    const dx = e.changedTouches[0].clientX - touchStartX;
    touchStartX = null;
    if (Math.abs(dx) > 40) {
      setShowcaseSlide(showcaseIndex + (dx < 0 ? 1 : -1));
      startAutoPlay();
    }
  }, { passive: true });

  carousel?.addEventListener('mouseenter', () => { isHovering = true; stopAutoPlay(); });
  carousel?.addEventListener('mouseleave', () => { isHovering = false; startAutoPlay(); });
  document.addEventListener('visibilitychange', () => (document.hidden ? stopAutoPlay() : startAutoPlay()));
  reducedMotion.addEventListener?.('change', () => (reducedMotion.matches ? stopAutoPlay() : startAutoPlay()));

  if (carousel && typeof IntersectionObserver !== 'undefined') {
    new IntersectionObserver((entries) => {
      carouselVisible = entries[0]?.isIntersecting ?? true;
      if (carouselVisible) startAutoPlay();
      else stopAutoPlay();
    }, { threshold: 0.05 }).observe(carousel);
  }

  setShowcaseSlide(0);
  startAutoPlay();
}

function hydrateShowcaseSlide(idx) {
  const img = document.querySelector(`#showcase-track .showcase-slide[data-slide-idx="${idx}"] img`);
  if (!img || img.src) return;
  img.src = renderShowcaseSnapshot(SHOWCASE_SLIDES[idx], idx);
}

document.querySelectorAll('.lang-btn').forEach((btn) => {
  btn.addEventListener('click', () => applyLanguage(btn.dataset.lang));
});

// Main Floor Animation Loop (24fps throttled in Live mode, true 0fps idle in Static / hidden / off-screen)
const LIVE_FRAME_MS = 1000 / 24;
let simElapsed = 0;
let lastFrameTime = performance.now();
let lastRenderTime = 0;
let demoVisible = false;
let demoAssetsReady = false;
let floorRafId = null;

function requestSingleFloorRender() {
  if (!demoAssetsReady) return;
  renderFloor(simElapsed);
}

function shouldRunFloorLoop() {
  return demoAssetsReady && demoVisible && !document.hidden && floorConfig.mode === 'live';
}

function stopFloorLoop() {
  if (floorRafId !== null) {
    cancelAnimationFrame(floorRafId);
    floorRafId = null;
  }
}

function tick(now) {
  floorRafId = null;
  if (!shouldRunFloorLoop()) return;
  if (now - lastRenderTime >= LIVE_FRAME_MS - 1) {
    const dt = Math.min(0.12, Math.max(0, (now - lastFrameTime) / 1000));
    lastFrameTime = now;
    lastRenderTime = now;
    simElapsed += dt;
    stepSimulation(simElapsed, dt);
    renderFloor(simElapsed);
  }
  floorRafId = requestAnimationFrame(tick);
}

function syncFloorLoop() {
  if (shouldRunFloorLoop()) {
    if (floorRafId === null) {
      lastFrameTime = performance.now();
      lastRenderTime = 0;
      floorRafId = requestAnimationFrame(tick);
    }
  } else {
    stopFloorLoop();
    if (demoAssetsReady && demoVisible && !document.hidden) {
      renderFloor(simElapsed);
    }
  }
}

function ensureDemoBooted() {
  if (demoAssetsReady) return;
  loadAllDemoAssets().then(() => {
    if (demoAssetsReady) return;
    demoAssetsReady = true;
    stepSimulation(0.01, 0.01);
    renderFloor(0.01);
    syncFloorLoop();
  });
}

if (floorCanvas) {
  new IntersectionObserver((entries) => {
    demoVisible = entries[0]?.isIntersecting ?? false;
    if (demoVisible) ensureDemoBooted();
    syncFloorLoop();
  }, { threshold: 0.05 }).observe(floorCanvas);

  // Preload demo assets slightly before the user scrolls down into #demo
  new IntersectionObserver((entries, obs) => {
    if (entries[0]?.isIntersecting) {
      ensureDemoBooted();
      obs.disconnect();
    }
  }, { rootMargin: '450px 0px' }).observe(floorCanvas);

  window.addEventListener('resize', () => {
    if (demoAssetsReady) renderFloor(simElapsed);
  }, { passive: true });
}

document.addEventListener('visibilitychange', syncFloorLoop);

// Progressive Boot: paint Hero Slide 1 immediately, hydrate Slides 2-5 asynchronously
applyLanguage('en');
buildShowcaseCarouselShell();
loadSlideAssets(SHOWCASE_SLIDES[0]).then(async () => {
  hydrateShowcaseSlide(0);
  for (let i = 1; i < SHOWCASE_SLIDES.length; i++) {
    await loadSlideAssets(SHOWCASE_SLIDES[i]);
    await new Promise((resolve) => setTimeout(resolve, 16));
    hydrateShowcaseSlide(i);
  }
});
