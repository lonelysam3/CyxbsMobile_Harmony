import { fileIo } from '@kit.CoreFileKit';
import { http } from '@kit.NetworkKit';
import { ApiPaths } from '../../core/config/ApiConfig';
import { HttpClient } from '../../core/network/HttpClient';
import { TokenManager } from '../../core/network/TokenManager';
import { Logger } from '../../core/utils/Logger';
import { AuthRepository } from '../auth/AuthRepository';

const TAG: string = 'MineRepository';
const MAX_AVATAR_BYTES: number = 10 * 1024 * 1024;

/**
 * 修改个人资料请求参数（对齐上游 PUT /magipoke/person/info）
 */
export interface UpdateProfileParams {
  nickname: string;
  introduction: string;
  phone: string;
  qq: string;
  gender: string;
  birthday: string;
}

/**
 * 上传头像响应结构（对齐上游 PUT /magipoke/person/upload/avatar）
 */
export interface UploadAvatarBean {
  photo_src?: string;
  photosrc?: string;
}

/**
 * 个人中心资料与头像仓库
 */
export class MineRepository {
  private static instance: MineRepository | null = null;

  static getInstance(): MineRepository {
    if (MineRepository.instance === null) {
      MineRepository.instance = new MineRepository();
    }
    return MineRepository.instance;
  }

  async updatePersonInfo(params: UpdateProfileParams): Promise<void> {
    const parts: Array<http.MultiFormData> = [
      {
        name: 'nickname',
        contentType: 'text/plain',
        data: params.nickname.trim()
      },
      {
        name: 'introduction',
        contentType: 'text/plain',
        data: params.introduction.trim()
      },
      {
        name: 'phone',
        contentType: 'text/plain',
        data: params.phone.trim()
      },
      {
        name: 'qq',
        contentType: 'text/plain',
        data: params.qq.trim()
      },
      {
        name: 'gender',
        contentType: 'text/plain',
        data: params.gender.trim()
      },
      {
        name: 'birthday',
        contentType: 'text/plain',
        data: params.birthday.trim()
      }
    ];
    await HttpClient.getInstance().putMultipartStatus(ApiPaths.PERSON_INFO, parts, true);
    await AuthRepository.getInstance().fetchAndCacheUserInfo();
    Logger.info(TAG, 'Updated person info');
  }

  async uploadAvatarFromUri(fileUri: string): Promise<string> {
    const stuNum: string = TokenManager.getInstance().getStuNum();
    if (stuNum.length === 0) {
      throw new Error('请先登录后再上传头像');
    }

    let file: fileIo.File | null = null;
    let buffer: ArrayBuffer;
    try {
      file = fileIo.openSync(fileUri, fileIo.OpenMode.READ_ONLY);
      const stat: fileIo.Stat = fileIo.statSync(file.fd);
      if (stat.size <= 0) {
        throw new Error('所选图片为空');
      }
      if (stat.size > MAX_AVATAR_BYTES) {
        throw new Error('图片大小不能超过 10 MB');
      }
      buffer = new ArrayBuffer(stat.size);
      fileIo.readSync(file.fd, buffer);
    } finally {
      if (file !== null) {
        try {
          fileIo.closeSync(file);
        } catch (_closeErr) {
          // 忽略关闭异常
        }
      }
    }

    const lowerUri: string = fileUri.toLowerCase();
    const isPng: boolean = lowerUri.endsWith('.png');
    const mimeType: string = isPng ? 'image/png' : 'image/jpeg';
    const fileName: string = isPng ? 'avatar.png' : 'avatar.jpg';

    const parts: Array<http.MultiFormData> = [
      {
        name: 'stunum',
        contentType: 'text/plain',
        data: stuNum
      },
      {
        name: 'fold',
        contentType: mimeType,
        remoteFileName: fileName,
        data: buffer
      }
    ];

    const res: UploadAvatarBean = await HttpClient.getInstance().putMultipart<UploadAvatarBean>(
      ApiPaths.PERSON_UPLOAD_AVATAR,
      parts,
      true
    );
    await AuthRepository.getInstance().fetchAndCacheUserInfo();
    const uploadedUrl: string = res !== undefined
      ? (res.photo_src !== undefined && res.photo_src.length > 0
        ? res.photo_src
        : (res.photosrc !== undefined ? res.photosrc : ''))
      : '';
    Logger.info(TAG, `Uploaded avatar: ${uploadedUrl}`);
    return uploadedUrl;
  }
}
