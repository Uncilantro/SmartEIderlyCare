export const covers = {
  family:'母女共餐', plate:'均衡餐盘', fruit:'鲜苹果与饮水', rice:'土豆炖鸡和米饭',
  silent:'居家量血压', salt:'厨房调味', fry:'清蒸鱼', grain:'五谷杂粮',
  sauce:'外出就餐', breakfast:'家常早餐', drink:'日常饮水', vegetables:'彩色蔬菜'
};
export function coverFor(row) {
  const key = row.id.startsWith('guide-') ? row.id.slice(6) : '';
  const selected = row.cover ?? (key === 'why' ? 'family' : key);
  return Object.hasOwn(covers, selected) ? selected : '';
}
