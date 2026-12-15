// 虚构档案和历史指标种子；不含硬件或模拟上报流程。
export const seed = {
  "elders": [
    {
      "id": "E001",
      "name": "林玉兰",
      "age": 72,
      "sex": "女",
      "area": "晨光社区",
      "address": "晨光社区 3 栋",
      "contact": "林悦",
      "phone": "138****2086",
      "history": "高血压",
      "consent": true,
      "relation": "母亲"
    },
    {
      "id": "E002",
      "name": "周国平",
      "age": 78,
      "sex": "男",
      "area": "晨光社区",
      "address": "晨光社区 8 栋",
      "contact": "周明",
      "phone": "139****6172",
      "history": "糖尿病",
      "consent": true,
      "relation": "父亲"
    },
    {
      "id": "E003",
      "name": "许秀珍",
      "age": 69,
      "sex": "女",
      "area": "松柏社区",
      "address": "松柏社区 2 栋",
      "contact": "许琳",
      "phone": "137****4305",
      "history": "无特殊病史",
      "consent": true,
      "relation": "祖母"
    },
    {
      "id": "E004",
      "name": "陈建华",
      "age": 81,
      "sex": "男",
      "area": "松柏社区",
      "address": "松柏社区 6 栋",
      "contact": "陈宁",
      "phone": "136****9221",
      "history": "冠心病",
      "consent": true,
      "relation": "父亲"
    }
  ],
  "readings": [
    {
      "id": "R001",
      "elderId": "E001",
      "time": "2026-10-20T08:30:00",
      "heart": 73,
      "systolic": 129,
      "diastolic": 79,
      "oxygen": 98,
      "temp": 36.5
    },
    {
      "id": "R002",
      "elderId": "E002",
      "time": "2026-10-20T08:25:00",
      "heart": 91,
      "systolic": 151,
      "diastolic": 92,
      "oxygen": 97,
      "temp": 36.7
    },
    {
      "id": "R003",
      "elderId": "E003",
      "time": "2026-10-20T08:20:00",
      "heart": 68,
      "systolic": 118,
      "diastolic": 74,
      "oxygen": 99,
      "temp": 36.3
    },
    {
      "id": "R004",
      "elderId": "E004",
      "time": "2026-10-20T07:50:00",
      "heart": 79,
      "systolic": 138,
      "diastolic": 84,
      "oxygen": 96,
      "temp": 36.6
    },
    {
      "id": "R005",
      "elderId": "E001",
      "time": "2026-10-19T18:30:00",
      "heart": 78,
      "systolic": 132,
      "diastolic": 82,
      "oxygen": 98,
      "temp": 36.5
    },
    {
      "id": "R006",
      "elderId": "E001",
      "time": "2026-10-19T12:30:00",
      "heart": 74,
      "systolic": 126,
      "diastolic": 80,
      "oxygen": 97,
      "temp": 36.4
    },
    {
      "id": "R007",
      "elderId": "E001",
      "time": "2026-10-19T07:30:00",
      "heart": 71,
      "systolic": 124,
      "diastolic": 78,
      "oxygen": 98,
      "temp": 36.5
    }
  ]
};
