// Sinh tự động bằng xlsx2gs.py từ Docs/Khao_sat_nguoi_hoc_PB07.xlsx. Không sửa tay.
// Cách dùng: đăng nhập tài khoản đồ án, mở https://script.new, dán toàn bộ file này, bấm Chạy.
const DATA = {
  "title": "Khảo sát nhu cầu luyện hội thoại tiếng Anh với AI",
  "intro": "Xin chào! Mình là Hà Anh Quân, sinh viên Học viện Kỹ thuật Mật mã, đang làm đồ án tốt nghiệp về ứng dụng luyện hội thoại tiếng Anh với AI. Khảo sát mất khoảng 5–7 phút, hoàn toàn ẩn danh: không thu thập tên, email hay số điện thoại. Câu trả lời chỉ dùng cho đồ án và được tổng hợp dưới dạng số liệu chung. Bạn có thể dừng bất kỳ lúc nào.",
  "outro": "Cảm ơn bạn đã dành thời gian! Kết quả tổng hợp sẽ được dùng trong đồ án tốt nghiệp và không chứa thông tin định danh.",
  "sections": [
    {
      "title": "Lời mời và đồng ý",
      "questions": [
        {
          "no": 1,
          "title": "Bạn có đồng ý tham gia khảo sát và cho phép dùng câu trả lời (ẩn danh) cho đồ án tốt nghiệp không?",
          "type": "radio",
          "required": true,
          "other": false,
          "options": [
            "Tôi đồng ý tham gia",
            "Tôi không đồng ý (kết thúc khảo sát)"
          ],
          "consent": true
        }
      ]
    },
    {
      "title": "Thông tin chung",
      "questions": [
        {
          "no": 2,
          "title": "Hiện tại bạn là:",
          "type": "radio",
          "required": true,
          "other": true,
          "options": [
            "Sinh viên năm 1–2",
            "Sinh viên năm 3–5",
            "Người đi làm dưới 3 năm",
            "Người đi làm từ 3 năm trở lên"
          ]
        },
        {
          "no": 3,
          "title": "Bạn tự đánh giá khả năng nói tiếng Anh của mình ở mức nào?",
          "type": "radio",
          "required": true,
          "other": false,
          "options": [
            "Mới bắt đầu: chỉ nói được từ và cụm từ đơn giản",
            "A2: nói được câu ngắn về chủ đề quen thuộc",
            "B1: duy trì được hội thoại đơn giản về chủ đề quen thuộc",
            "B2: trao đổi khá tự nhiên về nhiều chủ đề",
            "Trên B2",
            "Không rõ"
          ]
        },
        {
          "no": 4,
          "title": "Bạn học tiếng Anh giao tiếp chủ yếu để làm gì? (chọn tối đa 2)",
          "type": "checkbox",
          "required": true,
          "other": true,
          "options": [
            "Du lịch",
            "Phỏng vấn xin việc",
            "Giao tiếp trong công việc hằng ngày",
            "Thi chứng chỉ (IELTS, TOEIC…)",
            "Học tập, du học"
          ],
          "max": 2
        },
        {
          "no": 5,
          "title": "Bạn thường dùng điện thoại chạy hệ điều hành nào?",
          "type": "radio",
          "required": true,
          "other": false,
          "options": [
            "Android",
            "iOS (iPhone)",
            "Cả hai"
          ]
        }
      ]
    },
    {
      "title": "Thói quen luyện nói",
      "questions": [
        {
          "no": 6,
          "title": "Trong 3 tháng gần đây, bạn luyện nói tiếng Anh bao lâu một lần?",
          "type": "radio",
          "required": true,
          "other": false,
          "options": [
            "Hầu như mỗi ngày",
            "Vài lần một tuần",
            "Vài lần một tháng",
            "Hiếm khi hoặc không"
          ]
        },
        {
          "no": 7,
          "title": "Bạn đang luyện nói bằng cách nào? (chọn nhiều)",
          "type": "checkbox",
          "required": true,
          "other": true,
          "options": [
            "Ứng dụng luyện nói, luyện phát âm",
            "Trò chuyện với chatbot AI",
            "Lớp học, trung tâm",
            "Nói với bạn bè, người nước ngoài",
            "Tự nói một mình, ghi âm lại",
            "Chưa luyện nói"
          ]
        },
        {
          "no": 8,
          "title": "Bạn có thể dành bao nhiêu phút mỗi ngày để luyện nói với một ứng dụng?",
          "type": "radio",
          "required": true,
          "other": false,
          "options": [
            "Dưới 5 phút",
            "5 phút",
            "10 phút",
            "15 phút",
            "30 phút",
            "Trên 30 phút"
          ]
        },
        {
          "no": 9,
          "title": "Bạn muốn luyện hội thoại trong những tình huống nào? (chọn tối đa 4)",
          "type": "checkbox",
          "required": true,
          "other": true,
          "options": [
            "Gọi món ở nhà hàng, quán cà phê",
            "Đặt phòng, nhận phòng khách sạn",
            "Làm thủ tục ở sân bay",
            "Hỏi đường, đi lại",
            "Mua sắm",
            "Phỏng vấn xin việc",
            "Họp, trao đổi với đồng nghiệp",
            "Gọi điện, nói chuyện với khách hàng",
            "Khám bệnh",
            "Làm quen, trò chuyện xã giao"
          ],
          "max": 4
        }
      ]
    },
    {
      "title": "Khó khăn khi nói",
      "questions": [
        {
          "no": 10,
          "title": "Khi nói tiếng Anh, điều gì khiến bạn khó khăn nhất? (chọn tối đa 3)",
          "type": "checkbox",
          "required": true,
          "other": true,
          "options": [
            "Sợ nói sai, ngại bị đánh giá",
            "Phản xạ chậm, phải nghĩ lâu",
            "Thiếu từ vựng",
            "Hay sai ngữ pháp",
            "Phát âm chưa chuẩn",
            "Không có người để luyện cùng",
            "Không biết mình sai ở đâu",
            "Khó duy trì thói quen"
          ],
          "max": 3
        },
        {
          "no": 11,
          "title": "Bạn nghĩ mình hay mắc lỗi ngữ pháp nào khi nói? (chọn nhiều)",
          "type": "checkbox",
          "required": true,
          "other": false,
          "options": [
            "Thì của động từ (ví dụ: dùng hiện tại thay vì quá khứ)",
            "Mạo từ a / an / the",
            "Chia động từ theo chủ ngữ (he go → he goes)",
            "Giới từ (in / on / at…)",
            "Trật tự từ trong câu",
            "Dạng từ (ví dụ: success / successful)",
            "Số ít, số nhiều",
            "Không rõ"
          ]
        },
        {
          "no": 12,
          "title": "Mức độ đồng ý: \"Tôi sẽ tự tin hơn nếu được luyện nói với AI trước khi nói với người thật.\"",
          "type": "scale",
          "required": true,
          "options": [
            "Hoàn toàn không đồng ý",
            "Hoàn toàn đồng ý"
          ]
        }
      ]
    },
    {
      "title": "Phản hồi và góp ý",
      "questions": [
        {
          "no": 13,
          "title": "Khi luyện hội thoại với AI, bạn muốn nhận góp ý vào lúc nào?",
          "type": "radio",
          "required": true,
          "other": false,
          "options": [
            "Ngay sau mỗi câu tôi nói",
            "Chỉ khi tôi bấm xem (có dấu hiệu nhỏ báo câu nào có lỗi)",
            "Chỉ sau khi kết thúc cả cuộc hội thoại",
            "Tôi muốn tự chọn tùy lúc"
          ]
        },
        {
          "no": 14,
          "title": "Bạn muốn góp ý tập trung vào điều gì? (chọn tối đa 3)",
          "type": "checkbox",
          "required": true,
          "other": true,
          "options": [
            "Lỗi ngữ pháp và cách sửa",
            "Câu trả lời có đúng ý, hợp ngữ cảnh không",
            "Có dùng được từ vựng cần học không",
            "Nói có trôi chảy, ngắt nghỉ hợp lý không",
            "Phát âm",
            "Cách nói tự nhiên hơn"
          ],
          "max": 3
        },
        {
          "no": 15,
          "title": "Bạn muốn phần giải thích lỗi viết bằng ngôn ngữ nào?",
          "type": "radio",
          "required": true,
          "other": false,
          "options": [
            "Tiếng Việt",
            "Tiếng Anh",
            "Cả hai (tiếng Việt kèm thuật ngữ tiếng Anh)"
          ]
        },
        {
          "no": 16,
          "title": "Mỗi câu nói, bạn muốn AI chỉ ra tối đa bao nhiêu lỗi?",
          "type": "radio",
          "required": true,
          "other": false,
          "options": [
            "1 lỗi quan trọng nhất",
            "2–3 lỗi",
            "Tất cả các lỗi"
          ]
        },
        {
          "no": 17,
          "title": "Mức độ đồng ý: \"Tôi sẽ tin góp ý của ứng dụng hơn nếu ứng dụng công bố độ chính xác của phần chấm.\"",
          "type": "scale",
          "required": true,
          "options": [
            "Hoàn toàn không đồng ý",
            "Hoàn toàn đồng ý"
          ]
        }
      ]
    },
    {
      "title": "Cá nhân hóa",
      "questions": [
        {
          "no": 18,
          "title": "Nếu ứng dụng gợi ý bài luyện tiếp theo, bạn có muốn biết lý do gợi ý không? (ví dụ: \"Vì bạn hay sai mạo từ trong 3 buổi gần đây\")",
          "type": "radio",
          "required": true,
          "other": false,
          "options": [
            "Rất muốn",
            "Có cũng được",
            "Không cần, chỉ cần gợi ý"
          ]
        },
        {
          "no": 19,
          "title": "Trước khi luyện lần đầu, bạn có sẵn lòng trả lời 5 câu hỏi ngắn (trình độ, mục tiêu, thời gian, điểm yếu) để ứng dụng gợi ý bài phù hợp không?",
          "type": "radio",
          "required": true,
          "other": false,
          "options": [
            "Có",
            "Có, nếu cho phép bỏ qua",
            "Không"
          ]
        }
      ]
    },
    {
      "title": "Dữ liệu và quyền riêng tư",
      "questions": [
        {
          "no": 20,
          "title": "Ứng dụng cần gửi giọng nói của bạn tới dịch vụ AI để nhận dạng và chấm. Điều gì giúp bạn yên tâm hơn? (chọn nhiều)",
          "type": "checkbox",
          "required": true,
          "other": false,
          "options": [
            "Được giải thích rõ dữ liệu dùng để làm gì",
            "Được hỏi ý kiến trước khi gửi",
            "Có thể xóa tài khoản và toàn bộ dữ liệu",
            "Ghi âm không lưu lâu dài",
            "Không dùng dữ liệu cho mục đích khác",
            "Tôi không lo lắng về việc này"
          ]
        }
      ]
    },
    {
      "title": "Kết thúc",
      "questions": [
        {
          "no": 21,
          "title": "Bạn có mong muốn hoặc góp ý gì khác cho một ứng dụng luyện hội thoại tiếng Anh với AI không?",
          "type": "text",
          "required": false
        }
      ]
    }
  ]
};

function createSurveyForm() {
  // false = chưa xuất bản: chờ GVHD duyệt xong mới bấm Xuất bản trong form.
  const form = FormApp.create(DATA.title, false);
  form.setTitle(DATA.title)
    .setDescription(DATA.intro)
    .setConfirmationMessage(DATA.outro)
    .setCollectEmail(false)            // ẩn danh
    .setLimitOneResponsePerUser(false) // giới hạn 1 lần sẽ bắt đăng nhập Google
    .setAllowResponseEdits(false)
    .setPublishingSummary(false)
    .setProgressBar(true);

  DATA.sections.forEach(function (s, i) {
    // Phần 0 nằm ở trang đầu, ngay dưới lời mời; các phần sau mỗi phần một trang.
    if (i > 0) form.addPageBreakItem().setTitle(s.title);
    s.questions.forEach(function (q) { addQuestion(form, q); });
  });

  Logger.log('Link sửa: ' + form.getEditUrl());
  Logger.log('Link trả lời: ' + form.getPublishedUrl());
}

function addQuestion(form, q) {
  let item;
  if (q.type === 'radio') {
    item = form.addMultipleChoiceItem();
    if (q.consent) {
      // Không đồng ý thì gửi form luôn, không hỏi thêm câu nào.
      const go = FormApp.PageNavigationType;
      item.setChoices(q.options.map(function (o) {
        return item.createChoice(o, /không đồng ý/.test(o) ? go.SUBMIT : go.CONTINUE);
      }));
    } else {
      item.setChoiceValues(q.options);
    }
    if (q.other) item.showOtherOption(true);
  } else if (q.type === 'checkbox') {
    item = form.addCheckboxItem().setChoiceValues(q.options);
    if (q.other) item.showOtherOption(true);
    if (q.max) {
      item.setValidation(FormApp.createCheckboxValidation()
        .setHelpText('Bạn chọn tối đa ' + q.max + ' ý nhé.')
        .requireSelectAtMost(q.max).build());
    }
  } else if (q.type === 'scale') {
    item = form.addScaleItem().setBounds(1, 5).setLabels(q.options[0], q.options[1]);
  } else {
    item = form.addParagraphTextItem();
  }
  item.setTitle(q.title).setRequired(q.required);
}
