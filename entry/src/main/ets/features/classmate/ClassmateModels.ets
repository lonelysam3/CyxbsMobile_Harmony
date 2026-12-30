/**
 * 搜索同学接口返回的原始字段（兼容上游双字段名）
 */
export interface StudentRawItem {
  name?: string;
  stu_name?: string;
  stunum?: string;
  stu_num?: string;
  classnum?: string;
  gender?: string;
  grade?: string;
  major?: string;
  depart?: string;
}

/**
 * 归一化后的学生信息
 */
export interface StudentItem {
  stuNum: string;
  name: string;
  major: string;
  depart: string;
  classNum: string;
  grade: string;
}

/**
 * 关联同学响应（对齐 GET/PUT /magipoke-jwzx/kebiao/relevance/）
 */
export interface LinkStuBean {
  stuNum: string;
  major: string;
  name: string;
  selfNum: string;
}
